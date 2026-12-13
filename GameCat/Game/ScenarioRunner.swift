import Foundation
import UIKit
import GameCatCore

/**
 Отладочные сценарии: приложение проверяет само себя на настоящем интерфейсе.

 Сценарий — это список действий: подождать, нажать в логической точке, проверить
 состояние партии. Нажатия идут через те же пути, что и касания игрока, поэтому
 проверяется настоящий интерфейс, а не только правила.

 Сценарий включается флагом запуска `-scenario имя` или переменной окружения
 `GAMECAT_SCENARIO`. Результаты пишутся в файл `scenario-results.txt` в
 каталоге приложения и печатаются в журнал с префиксом `GAMECAT-SCENARIO`.

 Зерно партии задаётся флагом `-seed N`: проверка должна повторяться, поэтому
 партия идёт по фиксированному зерну.
 */
@MainActor
final class ScenarioRunner {
    /// Имя сценария.
    enum Scenario: String, CaseIterable {
        /// Меню: сложность, звук, выбор комнаты.
        case menu
        /// Полная партия автопилотом.
        case fullGame
        /// Пауза, «Вернуться в бой» и смена сложности на ходу.
        case pause
        /// Покупка постоянного улучшения за медали.
        case profile
        /// Закрытая комната не выбирается.
        case lockedRoom
        case unlockKitchen
        case resumePantry
        case touches, layout, replay, search, hint, shotPantry, shotAttic
        case bothChapters, resumeAnnex, shotLibrary, shotWorkshop, shotGreenhouse
        case startup, benchmark, resources
        /// Доступность: подписи, размеры касания, объявления на настоящем телефоне.
        case accessibility
        case shotMenu
        case combat, saveFight, resumeFight, resumeVictory
        /// Кнопка «Ещё раз» на экране итога.
        case restart
        /// Экран поражения.
        case defeat
        /// Снимок боя: партия идёт и стоит.
        case shotBattle
        /// Снимок выбора улучшения: экран выбора стоит.
        case shotUpgrade
        /// Снимок победы: экран итога стоит.
        case shotVictory
        /// Снимок поражения: экран поражения стоит.
        case shotDefeat
    }

    /// Действие сценария.
    private enum Action {
        /// Подождать указанное время, с.
        case wait(Double)
        case measure(String), stress, restartSample, checkResources
        /// Проверить доступность живого интерфейса.
        case accessibilityAudit
        /// Проверить, что панель боя помещается при текущем размере текста.
        case checkHUD
        /// Запомнить состояние перед сбором при выключенных вспышках.
        case startQuietCheck
        /// Сравнить состояние после сбора при выключенных вспышках.
        case finishQuietCheck
        /// Проверить, что объявление VoiceOver не мешает действию.
        case announcementDoesNotBlock
        case snapshotPause
        case verifyPause
        case holdFrame
        case prepareCombat
        /// Нажать в логической точке поля.
        case tap(x: Double, y: Double)
        case press(String)
        case interrupt, acceptCard, burst, compareInput
        /// Проверить состояние партии.
        case check(String, (GameController) -> Bool)
        /// Запомнить значение, чтобы потом проверить, что оно изменилось.
        case remember(key: String, (GameController) -> String)
        /// Проверить, что значение изменилось.
        case checkChanged(String, key: String, (GameController) -> String)
        /// Записать в отчёт значение состояния.
        case note(String, (GameController) -> String)
        /// Ждать, пока условие не станет истинным (или не выйдет время).
        case waitUntil(String, timeout: Double, (GameController) -> Bool)
        /// Включить автопилот.
        case autopilot(Bool)
        /// Выбирает ли автопилот улучшения сам.
        case autoChooseUpgrades(Bool)
        /// Выдать медали профилю.
        case grantMedals(Int)
        /// Довести кота до гибели.
        case exhaustCat
        /// Закончить сценарий.
        case finish
    }

    /// Сценарий по флагам запуска или окружению.
    static func scenarioByLaunch() -> Scenario? {
        guard Bundle.main.bundleIdentifier == "com.brikalov.gamecat.scenarios" else { return nil }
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

    /// Только отдельная установка QA. Два запуска unlock составляют один тест.
    static func prepareFixture() {
        guard let scenario = scenarioByLaunch(), ![.resumePantry, .resumeFight, .resumeVictory, .resumeAnnex].contains(scenario) else { return }
        var settings = GameSettings.default
        if scenario == .startup || scenario == .benchmark { settings.sound = false }
        Store.saveSettings(settings)
        Store.saveProfile(.empty)
    }

    private(set) var holdingFrame = false
    private var pausedState: Data?

    private func snapshot(_ state: GameState) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try? encoder.encode(state)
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
    private var verifiedBursts = 0
    private var previousIdlePolicy: Bool?
    /// Состояние до сбора при выключенных вспышках.
    private var quietBaseline: (effects: Int, found: Int)?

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
        case .checkResources:
            report.append(scene.verifyResourceRetry() ? "OK: экран ошибки и повтор загрузки" : "FAIL: повтор загрузки")
            let original = AssetLibrary.shared
            do {
                _ = try AssetLibrary.install(missing: "floor")
                report.append("FAIL: отсутствие фона пропущено")
            } catch {
                report.append(original === AssetLibrary.shared ? "OK: сбой фона изолирован" : "FAIL: пакет частично опубликован")
            }
            let bad = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
            do {
                try Data("invalid png".utf8).write(to: bad)
                defer { try? FileManager.default.removeItem(at: bad) }
                do {
                    _ = try AssetLibrary.install(invalidItem: bad)
                    report.append("FAIL: повреждённый предмет загружен")
                } catch {
                    report.append(original === AssetLibrary.shared ? "OK: повреждённый PNG отклонён" : "FAIL: потеряна библиотека")
                }
            } catch { report.append("FAIL: нет тестового PNG") }
            do {
                _ = try AssetLibrary.install(missing: ExtraAsset.glint.rawValue)
                let optional = AssetLibrary.shared.texture(ExtraAsset.glint.rawValue) == nil
                let decoded = try AssetLibrary.install(audit: true)
                let audio = SoundPlayer.check()
                let noSound = SoundPlayer.check(missing: .pickup)
                let success = audio == 12 && noSound == 11 && optional && AssetLibrary.shared.isLoaded
                report.append(success ? "OK: PNG \(decoded), WAV \(audio), без одного WAV \(noSound), без блика" : "FAIL: ресурсы")
            } catch {
                report.append("FAIL: \(error)")
            }
        case .measure(let name):
            // Only the isolated, unattended benchmark runs longer than auto-lock.
            if scenario == .benchmark && name == "menu" {
                previousIdlePolicy = UIApplication.shared.isIdleTimerDisabled
                UIApplication.shared.isIdleTimerDisabled = true
            }
            scene.probe?.phase(name, created: scene.createdEffects)
            if name.isEmpty {
                guard let probe = scene.probe, !probe.report.isEmpty else {
                    report.append("FAIL: нет данных профилировщика")
                    return
                }
                report.append(probe.report)
                if scenario == .benchmark {
                    for phase in ["menu", "fight", "burst"] where !probe.report.contains("PERF " + phase + " frames=") {
                        report.append("FAIL: отсутствует фаза " + phase)
                    }
                    report.append(verifiedBursts == 20 ? "OK: 20 серий по 6 находок" : "FAIL: потеряно касание")
                }
            }
        case .stress:
            controller.state.cat.health = 100000
            controller.state.cat.maxHealth = 100000
        case .accessibilityAudit:
            guard let root = scene.view else {
                report.append("FAIL: нет корневого view")
                return
            }
            for line in AccessibilityAudit.lines(in: root) {
                report.append(line.ok ? "OK: \(line.text)" : "FAIL: \(line.text)")
            }
        case .checkHUD:
            report.append(scene.verifyHUD() ? "OK: размеры HUD при текущем шрифте" : "FAIL: перекрытие HUD")
        case .startQuietCheck:
            guard let item = controller.state.items.first else {
                report.append("FAIL: нет вещей для проверки вспышек")
                return
            }
            quietBaseline = (scene.createdEffects, controller.state.roomFound)
            scene.tap(logicalX: item.x, logicalY: item.y)
        case .finishQuietCheck:
            guard let baseline = quietBaseline else {
                report.append("FAIL: нет исходных значений для проверки вспышек")
                return
            }
            let sameEffects = scene.createdEffects == baseline.effects
            let found = controller.state.roomFound > baseline.found
            report.append(sameEffects
                ? "OK: при выключенных вспышках эффекты не создаются"
                : "FAIL: при выключенных вспышках созданы эффекты")
            report.append(found
                ? "OK: без вспышек состояние остаётся понятным"
                : "FAIL: без вспышек состояние не изменилось")
        case .announcementDoesNotBlock:
            guard let item = controller.state.items.first else {
                report.append("FAIL: нет вещей для проверки объявления")
                return
            }
            let before = controller.state.roomFound
            UIAccessibility.post(notification: .announcement,
                                 argument: "Проверка объявления. Осталось вещей: \(controller.state.items.count)")
            scene.tap(logicalX: item.x, logicalY: item.y)
            let after = controller.state.roomFound
            report.append(after > before
                ? "OK: объявление не помешало сбору вещи"
                : "FAIL: объявление помешало сбору вещи")
        case .restartSample:
            controller.startNewGame()
            controller.state.phase = .fight
            for item in controller.state.items.prefix(6) { scene.tap(logicalX: item.x, logicalY: item.y) }
            if controller.state.roomFound == 6 { verifiedBursts += 1 }
        case .compareInput: replay(controller, scene)
        case .prepareCombat:
            let state = controller.state
            state.enemies = []
            state.wave.nextSpawnIn = 60
            state.cat.hunger = 0
            let enemy = spawnEnemy(state, .poisonMouse, 270, state.homeY)
            enemy.stunUntil = state.time + 10
            for x in [145.0, 390] {
                let mouse = spawnEnemy(state, .mouse, x, state.homeY + 20)
                mouse.dirX = x < 270 ? -1 : 1
                mouse.stunUntil = state.time + 10
            }
        case .snapshotPause:
            pausedState = snapshot(controller.state)
        case .verifyPause:
            let frozen = pausedState != nil && pausedState == snapshot(controller.state)
            report.append(frozen ? "OK: состояние заморожено" : "FAIL: игра изменилась на паузе")
        case .holdFrame:
            holdingFrame = true
            scene.setAutopilot(false)
            finish(controller: controller, message: "сценарий закончился")
        case let .wait(seconds):
            waitLeft = seconds
        case .burst:
            let ok = scene.verifyHUD()
            report.append(ok ? "OK: размеры HUD" : "FAIL: перекрытие HUD")
            let items = controller.state.items.prefix(6)
            for item in items { scene.tap(logicalX: item.x, logicalY: item.y) }
            let collected = controller.state.roomFound == 6
            report.append(collected ? "OK: шесть находок за кадр" : "FAIL: серия находок")
        case .acceptCard:
            guard let id = controller.state.roomOffer.first, scene.press("card." + id) else {
                report.append("FAIL: нет карточки")
                return
            }
        case .interrupt:
            scene.suspend()
            scene.resume()
        case let .press(id):
            if !scene.press(id) { report.append("FAIL: кнопка " + id + " не найдена") }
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
        case let .note(title, value):
            report.append("OK: \(title): \(value(controller))")
        case let .waitUntil(title, timeout, predicate):
            waiting = (title, timeout, predicate)
            waited = 0
        case let .autopilot(enabled):
            scene.setAutopilot(enabled)
        case let .autoChooseUpgrades(enabled):
            controller.autoChooseUpgrades = enabled
        case let .grantMedals(count):
            controller.grantMedals(count)
        case .exhaustCat:
            controller.exhaustCat()
        case .finish:
            finish(controller: controller, message: "сценарий закончился")
        }
    }

    /// Один и тот же поток воспроизводится в контроллере и в независимом состоянии ядра.
    private func replay(_ game: GameController, _ scene: GameScene) {
        game.startNewGame()
        let live = game.state
        let core = newRun(seed: live.seed, difficulty: live.difficulty, room: live.startingRoom,
                          permanentUpgrades: game.profile.coreUpgradeLevels)
        report.append("TRACE seed=\(core.seed) start=\(core.startingRoom) difficulty=\(core.difficulty) profile=\(game.profile.coreUpgradeLevels) medals=\(game.profile.medals)")
        func signature(_ s: GameState) -> String {
            let ids = s.items.map(\.id)
            let enemies = s.enemies.map { "\($0.id)/\($0.hp)/\($0.x)/\($0.y)" }
            return "\(s.phase) \(s.time) \(s.rng) \(s.cat.health) \(s.cat.hunger) \(s.cat.xp) \(ids) \(enemies) \(s.roomOffer) \(liveScore(s))"
        }
        let points = [Vec(x: 270, y: 207)] + core.items.map { Vec(x: $0.x, y: $0.y) }
        var tick = 0
        for point in points {
            for _ in 0..<(tick == 0 ? 100 : 18) {
                game.step(dt: STEP)
                step(core, STEP)
                tick += 1
                guard signature(live) == signature(core) else {
                    report.append("FAIL: до касания, шаг \(tick)")
                    return
                }
            }
            let target = targetAt(core, point.x, point.y)
            scene.tap(logicalX: point.x, logicalY: point.y)
            switch target {
            case .item(let id): _ = applyItem(core, id)
            case .enemy(let id):
                if !useBall(core, id) { _ = requestTarget(core, id) }
            case nil: break
            }
            report.append("TRACE tick=\(tick) x=\(point.x) y=\(point.y) target=\(String(describing: target)) found=\(live.roomFound) phase=\(live.phase)")
            guard signature(live) == signature(core) else {
                report.append("FAIL: после касания, шаг \(tick)")
                return
            }
        }
        report.append(live.phase == .upgrade ? "OK: совпали все шаги и касания" : "FAIL: маршрут не завершён")
    }

    /// Пишет отчёт и печатает его в журнал.
    private func finish(controller: GameController, message: String) {
        guard !finished else { return }
        finished = true
        if let previousIdlePolicy { UIApplication.shared.isIdleTimerDisabled = previousIdlePolicy }

        let token = ProcessInfo.processInfo.environment["GAMECAT_RUN_ID"] ?? "manual"
        let header = "\(token) \(scenario.rawValue) seed=\(controller.state.seed) fixture=1"
        let failures = report.filter { $0.hasPrefix("FAIL") }
        let status = failures.isEmpty ? "OK" : "FAIL"
        let lines = [header, "сценарий \(scenario.rawValue): \(status) (\(message))"] + report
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

    private static func controllerCounts(_ state: GameState) -> Bool {
        Campaign.route(from: state.startingRoom).allSatisfy { state.itemsByRoom[$0.id] == $0.goal }
    }

    /// Действия сценариев.
    private static func actions(for scenario: Scenario) -> [Action] {
        switch scenario {
        case .menu:
            return [
                .check("открыто меню настроек", { $0.screen == .settings }),
                .press("options"),
                .remember(key: "difficulty", { $0.settings.difficulty.rawValue }),
                .press("difficulty"),
                .wait(0.3),
                .checkChanged("сложность переключилась", key: "difficulty", { $0.settings.difficulty.rawValue }),
                .remember(key: "sound", { $0.settings.sound ? "вкл" : "выкл" }),
                .press("sound"),
                .wait(0.3),
                .checkChanged("звук переключился", key: "sound", { $0.settings.sound ? "вкл" : "выкл" }),
                .press("back"), .press("rooms"), .press("room.kitchen"), .press("back"),
                .wait(0.3),
                .check("стартовая комната — кухня", { $0.startRoom == .kitchen }),
                .press("play"),
                .wait(0.5),
                .check("партия началась", { $0.state.phase != .menu }),
                .finish,
            ]

        case .fullGame:
            return [
                .press("play"),
                .wait(0.5),
                .check("партия началась", { $0.state.phase != .menu }),
                .autopilot(true),
                .waitUntil("партия закончилась", timeout: 200, {
                    $0.state.phase == .won || $0.state.phase == .lost
                }),
                .note("время партии", { "\($0.state.time.formatted(.number.precision(.fractionLength(1)))) с" }),
                .note("итог", {
                    "волна \($0.state.wave.number), комнат \($0.state.stats.wavesCleared), "
                        + "вещей \($0.state.stats.itemsUsed), убито \($0.state.stats.kills), "
                        + "очки \(Int(scoreBreakdown($0.state).total))"
                }),
                .note("исход", { $0.state.phase.rawValue }),
                .check("победа", { $0.screen == .won && $0.state.phase == .won }),
                .check("45 находок", { $0.state.stats.itemsUsed == 45 }),
                .check("по 15 в каждой комнате", {
                    controllerCounts($0.state)
                }),
                .check("начислено ровно 6 медалей", { $0.profile.medals == 6 }),
                .check("открыта вторая глава", { $0.profile.isOpened(.library) && !$0.profile.isOpened(.workshop) }),
                .check("очки считаются", { scoreBreakdown($0.state).total > 0 }),
                .check("комнаты пройдены", { $0.state.stats.wavesCleared == 3 }),
                .autopilot(false),
                .finish,
            ]

        case .pause:
            return [
                .press("play"),
                .wait(0.5),
                .check("партия началась", { $0.state.phase != .menu }),
                .waitUntil("бой с врагом", timeout: 15, { !$0.state.enemies.isEmpty }),
                .press("pause"),
                .snapshotPause,
                .wait(3),
                .verifyPause,
                .wait(0.5),
                .check("пауза открыла меню", { $0.screen == .settings }),
                .check("партия на паузе", { $0.state.phase == .intro || $0.state.phase == .fight }),
                .remember(key: "difficulty", { $0.state.difficulty.rawValue }),
                .press("difficulty"),
                .wait(0.3),
                .check("ожидание подтверждения", { $0.state.difficulty == .normal }),
                .press("difficulty"),
                .checkChanged("сложность сменилась на ходу", key: "difficulty", { $0.state.difficulty.rawValue }),
                .press("play"),
                .wait(0.5),
                .check("вернулись в бой", { $0.screen == .none }),
                .check("партия продолжается", { $0.state.phase == .intro || $0.state.phase == .fight }),
                .finish,
            ]

        case .profile:
            return [
                .check("кухня открыта", { $0.profile.isOpened(.kitchen) }),
                .grantMedals(10),
                .press("profile"),
                .wait(0.3),
                .remember(key: "level", { "\($0.profile.level(of: "health"))" }),
                .remember(key: "medals", { "\($0.profile.medals)" }),
                .press("buy.health"),
                .press("buy.health"),
                .check("двойное касание списывает один раз", {
                    $0.profile.medals == 8 && $0.profile.level(of: "health") == 1
                }),
                .wait(0.3),
                .checkChanged("улучшение куплено", key: "level", { "\($0.profile.level(of: "health"))" }),
                .checkChanged("медали потрачены", key: "medals", { "\($0.profile.medals)" }),
                .note("профиль", {
                    "уровень здоровья \($0.profile.level(of: "health")), медали \($0.profile.medals)"
                }),
                .finish,
            ]

        case .lockedRoom:
            return [
                .check("пустой профиль", { $0.profile == .empty }),
                .press("rooms"),
                .press("room.pantry"),
                .check("кладовая не выбрана", { $0.startRoom == .kitchen }),
                .press("room.attic"),
                .check("чердак не выбран", { $0.startRoom == .kitchen }),
                .press("back"), .press("profile"),
                .press("buy.health"),
                .press("buy.stomach"),
                .press("buy.paws"),
                .press("buy.hide"),
                .press("buy.sense"),
                .check("покупки без медалей недоступны", { $0.profile == .empty }),
                .press("back"),
                .press("play"),
                .check("запущена кухня", { $0.state.phase == .intro && $0.state.wave.room == .kitchen }),
                .check("кухня открыта", { $0.profile.isOpened(.kitchen) }),
                .check("стартовая комната открыта", { $0.profile.isOpened($0.startRoom) }),
                .check("уровни улучшений не выше максимума", {
                    $0.profile.permanentUpgrades.allSatisfy { $0.value <= Profile.limit($0.key) }
                }),
                .check("улучшения профиля — из разрешённого списка", {
                    $0.profile.permanentUpgrades.keys.allSatisfy { Profile.permanentUpgradeIDs.contains($0) }
                }),
                .finish,
            ]

        case .unlockKitchen:
            return [
                .press("play"),
                .autoChooseUpgrades(false),
                .autopilot(true),
                .waitUntil("кухня пройдена", timeout: 60, { $0.screen == .upgrade }),
                .autopilot(false),
                .check("открыта только кладовая после кухни", {
                    $0.state.roomFound == 15 && $0.profile.isOpened(.pantry)
                        && !$0.profile.isOpened(.attic) && $0.profile.medals == 2
                }),
                .finish,
            ]
        case .resumePantry:
            return [
                .check("восстановлен выбор улучшения", { $0.screen == .upgrade && $0.state.roomOffer.count == 3 }),
                .acceptCard,
                .press("pause"), .press("leave"), .press("confirm"), .press("rooms"),
                .check("прогресс пережил перезапуск", {
                    $0.profile.medals == 2 && $0.profile.isOpened(.pantry) && !$0.profile.isOpened(.attic)
                }),
                .press("room.pantry"),
                .press("room.attic"),
                .check("закрытый чердак не меняет выбор", { $0.startRoom == .pantry }),
                .press("back"),
                .press("play"),
                .check("запущена кладовая", { $0.state.wave.room == .pantry && $0.state.phase == .intro }),
                .autoChooseUpgrades(false),
                .autopilot(true),
                .waitUntil("кладовая пройдена", timeout: 60, { $0.screen == .upgrade }),
                .autopilot(false),
                .check("теперь открыт чердак", { $0.profile.isOpened(.attic) && $0.profile.medals == 4 }),
                .finish,
            ]
        case .restart:
            return [
                .press("play"),
                .wait(0.5),
                .autopilot(true),
                .waitUntil("партия закончилась", timeout: 200, {
                    $0.state.phase == .won || $0.state.phase == .lost
                }),
                .wait(0.5),
                .check("экран итога показан", { $0.screen == .won || $0.screen == .lost }),
                .press("again"),
                .wait(0.5),
                .check("новая партия началась", { $0.state.phase == .intro || $0.state.phase == .fight }),
                .check("счёт новой партии обнулился", { $0.state.stats.itemsUsed == 0 }),
                .check("экран итога закрылся", { $0.screen == .none }),
                .finish,
            ]

        case .defeat:
            return [
                .press("play"),
                .wait(0.5),
                .check("партия началась", { $0.state.phase != .menu }),
                .exhaustCat,
                .waitUntil("кот погиб", timeout: 30, { $0.state.phase == .lost }),
                .wait(0.5),
                .check("экран поражения показан", { $0.screen == .lost }),
                .note("итог поражения", {
                    "вещей \($0.state.stats.itemsUsed), причина \($0.state.stats.deathCause?.rawValue ?? "—")"
                }),
                .press("again"),
                .wait(0.5),
                .check("новая партия началась", { $0.state.phase == .intro || $0.state.phase == .fight }),
                .finish,
            ]

        case .saveFight:
            return [
                .press("play"),
                .autopilot(true),
                .waitUntil("получены находки", timeout: 15, { $0.state.roomFound >= 4 }),
                .autopilot(false),
                .interrupt,
                .check("пауза после прерывания", { $0.screen == .settings }),
                .snapshotPause, .wait(30), .verifyPause,
                .finish,
            ]
        case .resumeFight:
            return [
                .check("восстановлен бой", { $0.state.phase == .fight && $0.state.roomFound >= 4 && $0.screen == .settings }),
                .snapshotPause, .press("retry"), .press("cancel"), .verifyPause,
                .press("play"), .wait(0.3),
                .check("можно продолжать", { $0.screen == .none }),
                .finish,
            ]
        case .resumeVictory:
            return [
                .check("восстановлен итог", { $0.screen == .won && $0.profile.medals == 6 && $0.rewards.count == 3 }),
                .press("score"), .press("back"),
                .check("награда не задвоена", { $0.profile.medals == 6 }),
                .finish,
            ]
        case .combat:
            return [
                .press("options"), .press("sound"), .press("back"),
                .press("play"),
                .waitUntil("бой", timeout: 10, { $0.state.phase == .fight }),
                .prepareCombat,
                .wait(2),
                .check("один сигнал голода при выключенном звуке", {
                    !$0.settings.sound && !SoundPlayer.shared.enabled && $0.hungerSignals == 1
                }),
                .tap(x: 270, y: 720),
                .check("предупреждение без укуса", {
                    $0.state.cat.targetQueue.isEmpty && $0.state.cat.currentTarget == nil
                        && $0.effects.contains { $0.text?.contains("Яд!") == true }
                }),
                .tap(x: 270, y: 720),
                .waitUntil("подтверждённый укус", timeout: 5, { $0.state.stats.poisonEaten == 1 }),
                .check("активно отравление", { isPoisoned($0.state) }),
                .holdFrame,
            ]
        case .layout:
            return [
                .press("play"),
                .waitUntil("поиск", timeout: 10, { $0.state.phase == .fight }),
                .burst,
                .holdFrame,
            ]
        case .bothChapters, .shotLibrary, .shotWorkshop, .shotGreenhouse:
            var steps: [Action] = [
                .press("play"), .autopilot(true),
                .waitUntil("первая глава", timeout: 100, { $0.screen == .won }),
                .autopilot(false),
                .check("открыта только библиотека", {
                    $0.profile.isOpened(.library) && !$0.profile.isOpened(.workshop) && $0.profile.medals == 6
                }),
                .press("nextChapter"),
                .check("новая партия второй главы", {
                    $0.state.startingRoom == .library && roomProgress($0.state).totalInRun == 45
                }),
                .autopilot(true),
            ]
            if scenario != .bothChapters {
                let room: RoomId = scenario == .shotLibrary ? .library : (scenario == .shotWorkshop ? .workshop : .greenhouse)
                steps += [
                    .waitUntil("вход", timeout: 100, { $0.state.wave.room == room }),
                    .autopilot(false),
                    .waitUntil("начало поиска", timeout: 10, { $0.state.phase == .fight }),
                    .check("15 целей", { $0.state.searchGoals.count == 15 && $0.state.roomFound == 0 }),
                    .holdFrame,
                ]
            } else {
                steps += [
                    .waitUntil("вторая глава", timeout: 100, { $0.screen == .won }),
                    .autopilot(false),
                    .check("все комнаты, обе главы", {
                        controllerCounts($0.state) && $0.profile.medals == 12 && RoomId.allCases.allSatisfy($0.profile.isOpened)
                    }), .finish,
                ]
            }
            return steps
        case .resumeAnnex:
            return [
                .check("сохранён итог второй главы", {
                    $0.screen == .won && $0.state.wave.room == .greenhouse && $0.profile.medals == 12
                }),
                .press("menu"), .press("rooms"), .press("room.workshop"), .press("back"), .press("play"),
                .check("маршрут из двух комнат", { roomProgress($0.state).totalInRun == 30 }),
                .finish,
            ]
        case .shotPantry, .shotAttic:
            let target: RoomId = scenario == .shotPantry ? .pantry : .attic
            return [
                .press("play"), .autopilot(true),
                .waitUntil("переход в комнату", timeout: 100, { $0.state.wave.room == target }),
                .autopilot(false),
                .waitUntil("поиск", timeout: 10, { $0.state.phase == .fight }),
                .check("полный список и нет контура", {
                    $0.state.searchGoals.count == 15 && $0.state.roomFound == 0 && $0.state.hintItemId == nil
                }),
                .holdFrame,
            ]
        case .search, .hint:
            return [
                .press("play"),
                .waitUntil("начало поиска", timeout: 12, { $0.state.phase == .fight }),
                .check("15 целей без выдачи позиций", {
                    $0.state.searchGoals.count == 15 && $0.state.hintItemId == nil
                }),
                .note("точки", { $0.state.items.map { "\(Int($0.x)),\(Int($0.y))" }.joined(separator: " ") }),
                scenario == .hint ? .waitUntil("контур", timeout: 18, { $0.state.hintItemId != nil }) : .wait(0.1),
                .holdFrame,
            ]
        case .resources: return [.checkResources, .finish]
        case .accessibility:
            return [
                .press("play"),
                .wait(0.8),
                .waitUntil("бой начался", timeout: 20, { $0.state.phase == .fight }),
                .accessibilityAudit,
                .checkHUD,
                .announcementDoesNotBlock,
                .press("pause"),
                .press("effects"),
                .check("эффекты снижены", { $0.settings.quietEffects == true }),
                .press("play"),
                .startQuietCheck,
                .wait(0.8),
                .finishQuietCheck,
                .finish,
            ]
        case .startup:
            return [.measure(""), .finish]
        case .benchmark:
            var steps: [Action] = [.measure("menu"), .wait(60), .press("play"),
                                   .waitUntil("бой", timeout: 20, { $0.state.phase == .fight }),
                                   .stress, .measure("fight"), .wait(60), .measure("burst")]
            for _ in 0..<20 { steps += [.restartSample, .wait(0.5)] }
            return steps + [.measure(""), .finish]
        case .replay: return [.compareInput, .finish]
        case .touches: return [.finish]
        case .shotMenu:
            return [.wait(0.2), .check("меню", { $0.screen == .settings }), .holdFrame]
        case .shotBattle:
            return [
                .press("play"),
                .autopilot(true),
                .waitUntil("сбор начался", timeout: 30, { $0.state.roomFound >= 4 }),
                .autopilot(false),
                .check("бой", { $0.state.phase == .fight && $0.screen == .none }),
                .holdFrame,
            ]
        case .shotUpgrade, .shotVictory, .shotDefeat:
            let target: ScreenId = scenario == .shotUpgrade ? .upgrade : (scenario == .shotVictory ? .won : .lost)
            return [
                .press("play"),
                .autoChooseUpgrades(target == .won),
                target == .lost ? .exhaustCat : .autopilot(true),
                .waitUntil("экран показан", timeout: 200, { $0.screen == target }),
                .autopilot(false),
                .holdFrame,
            ]
        }
    }
}
