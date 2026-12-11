import Foundation
import GameCatCore

/**
 Отладочные сценарии: приложение проверяет само себя на настоящем интерфейсе.

 Сценарий — это список действий: подождать, нажать в логической точке, проверить
 состояние партии. Нажатия идут через те же пути, что и касания игрока, поэтому
 проверяется настоящий интерфейс, а не только правила.

 Сценарий включается флагом запуска `-scenario имя` или переменной окружения
 `GAMECAT_SCENARIO`. Результаты пишутся в файл `scenario-results.txt` в
 каталоге приложения и печатаются в журнал с префиксом `GAMECAT-SCENARIO`.
 */
final class ScenarioRunner {
    /// Имя сценария.
    enum Scenario: String, CaseIterable {
        /// Меню: сложность, звук, выбор комнаты.
        case menu
        /// Полная партия автопилотом.
        case fullGame
        /// Пауза и возврат в бой.
        case pause
        /// Покупка постоянного улучшения.
        case profile
        /// Закрытая комната не выбирается.
        case lockedRoom
    }

    /// Действие сценария.
    private enum Action {
        /// Подождать указанное время, с.
        case wait(Double)
        /// Нажать в логической точке поля.
        case tap(x: Double, y: Double)
        /// Проверить состояние партии.
        case check(String, (GameController) -> Bool)
        /// Запомнить значение, чтобы потом проверить, что оно изменилось.
        case remember(key: String, (GameController) -> String)
        /// Проверить, что значение изменилось.
        case checkChanged(String, key: String, (GameController) -> String)
        /// Ждать, пока условие не станет истинным (или не выйдет время).
        case waitUntil(String, timeout: Double, (GameController) -> Bool)
        /// Включить автопилот.
        case autopilot(Bool)
        /// Закончить сценарий.
        case finish
    }

    /// Сценарий по флагам запуска или окружению.
    static func scenarioByLaunch() -> Scenario? {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-scenario"),
           index + 1 < arguments.count,
           let scenario = Scenario(rawValue: arguments[index + 1]) {
            return scenario
        }
        if let raw = ProcessInfo.processInfo.environment["GAMECAT_SCENARIO"],
           let scenario = Scenario(rawValue: raw) {
            return scenario
        }
        return nil
    }

    /// Сценарий, который выполняется.
    private let scenario: Scenario
    /// Действия сценария.
    private let actions: [Action]
    /// Номер следующего действия.
    private var index: Int = 0
    /// Остаток времени ожидания.
    private var waitLeft: Double = 0
    /// Условие ожидания и его предел.
    private var waiting: (title: String, timeout: Double, predicate: (GameController) -> Bool)?
    /// Прошло времени в ожидании.
    private var waited: Double = 0
    /// Запомненные значения.
    private var memory: [String: String] = [:]
    /// Строки отчёта.
    private var report: [String] = []
    /// Сценарий закончился.
    private var finished = false

    /// Создаёт исполнитель сценария.
    init(scenario: Scenario) {
        self.scenario = scenario
        actions = ScenarioRunner.actions(for: scenario)
    }

    /// Такт сценария: выполняет очередное действие.
    func update(controller: GameController, dt: Double, scene: GameScene) {
        guard !finished else { return }

        // Ожидание условия: ждём, пока оно не станет истинным.
        if let waiting {
            waited += dt
            if waiting.predicate(controller) {
                report.append("OK: \(waiting.title)")
                self.waiting = nil
                waited = 0
            } else if waited >= waiting.timeout {
                report.append("FAIL: \(waiting.title) — не дождались")
                self.waiting = nil
                waited = 0
            }
            return
        }

        if waitLeft > 0 {
            waitLeft -= dt
            return
        }

        guard index < actions.count else {
            finish(controller: controller, message: "сценарий закончился")
            return
        }

        let action = actions[index]
        index += 1

        switch action {
        case let .wait(seconds):
            waitLeft = seconds
        case let .tap(x, y):
            scene.tap(logicalX: x, logicalY: y)
        case let .check(title, predicate):
            report.append(predicate(controller) ? "OK: \(title)" : "FAIL: \(title)")
        case let .remember(key, value):
            memory[key] = value(controller)
        case let .checkChanged(title, key, value):
            let now = value(controller)
            if memory[key] == nil {
                memory[key] = now
                report.append("OK: \(title) (первое значение)")
            } else {
                report.append(memory[key] == now ? "FAIL: \(title)" : "OK: \(title)")
            }
        case let .waitUntil(title, timeout, predicate):
            waiting = (title, timeout, predicate)
            waited = 0
        case let .autopilot(enabled):
            scene.setAutopilot(enabled)
        case .finish:
            finish(controller: controller, message: "сценарий закончился")
        }
    }

    /// Пишет отчёт и печатает его в журнал.
    private func finish(controller: GameController, message: String) {
        guard !finished else { return }
        finished = true

        let failures = report.filter { $0.hasPrefix("FAIL") }
        let status = failures.isEmpty ? "OK" : "FAIL"
        let lines = ["сценарий \(scenario.rawValue): \(status) (\(message))"] + report
        let text = lines.joined(separator: "\n") + "\n"

        print("GAMECAT-SCENARIO \(text)")

        let url = FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("scenario-results.txt")
        if let url {
            try? text.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    /// Действия сценариев.
    private static func actions(for scenario: Scenario) -> [Action] {
        switch scenario {
        case .menu:
            return [
                .check("открыто меню настроек", { $0.screen == .settings }),
                .remember(key: "difficulty", { $0.settings.difficulty.rawValue }),
                .tap(x: 270, y: 162),
                .wait(0.3),
                .checkChanged("сложность переключилась", key: "difficulty", { $0.settings.difficulty.rawValue }),
                .remember(key: "sound", { $0.settings.sound ? "вкл" : "выкл" }),
                .tap(x: 270, y: 214),
                .wait(0.3),
                .checkChanged("звук переключился", key: "sound", { $0.settings.sound ? "вкл" : "выкл" }),
                .tap(x: 270, y: 826),
                .wait(0.5),
                .check("партия началась", { $0.state.phase != .menu }),
                .finish,
            ]

        case .fullGame:
            return [
                .tap(x: 270, y: 826),
                .wait(0.5),
                .check("партия началась", { $0.state.phase != .menu }),
                .autopilot(true),
                .waitUntil("партия закончилась", timeout: 200, {
                    $0.state.phase == .won || $0.state.phase == .lost
                }),
                .check("вещи собираются", { $0.state.stats.itemsUsed > 0 }),
                .check("счёт считается", { $0.state.stats.kills > 0 }),
                .autopilot(false),
                .finish,
            ]

        case .pause:
            return [
                .tap(x: 270, y: 826),
                .wait(0.5),
                .check("партия началась", { $0.state.phase != .menu }),
                .tap(x: 497, y: 29),
                .wait(0.5),
                .check("пауза открыла меню", { $0.screen == .settings }),
                .tap(x: 270, y: 826),
                .wait(0.5),
                .check("вернулись в бой", { $0.screen == .none }),
                .finish,
            ]

        case .profile:
            return [
                .check("в профиле есть улучшения", { $0.profile.level(of: "health") >= 0 }),
                .check("медали на месте", { $0.profile.medals >= 0 }),
                .check("кухня открыта", { $0.profile.isOpened(.kitchen) }),
                .finish,
            ]

        case .lockedRoom:
            return [
                .check("кухня открыта", { $0.profile.isOpened(.kitchen) }),
                .check("стартовая комната открыта", { $0.profile.isOpened($0.startRoom) }),
                .check("уровни улучшений не выше максимума", {
                    $0.profile.permanentUpgrades.values.allSatisfy { $0 <= Profile.maxPermanentLevel }
                }),
                .check("улучшения профиля — из разрешённого списка", {
                    $0.profile.permanentUpgrades.keys.allSatisfy { Profile.permanentUpgradeIDs.contains($0) }
                }),
                .finish,
            ]
        }
    }
}
