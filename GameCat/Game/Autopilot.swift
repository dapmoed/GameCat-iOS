import Foundation
import GameCatCore

/**
 Автопилот: сам нажимает на врагов и вещи.

 Нужен для проверок на симуляторе: партия проходится без рук, как в
 `scripts/game-play.mjs` в браузере. Решения бота берутся из ядра
 (`botActions`), нажатия идут через те же пути, что и у игрока.

 Включается флагом запуска `-autopilot` или переменной окружения
 `GAMECAT_AUTOPILOT=1`. Стратегия выбирается флагом
 `-autopilot-strategy careful|human|passive`.
 */
final class Autopilot {
    /// Включён ли автопилот по флагам запуска или окружению.
    static var isEnabledByLaunch: Bool {
        if ProcessInfo.processInfo.arguments.contains("-autopilot") { return true }
        let value = ProcessInfo.processInfo.environment["GAMECAT_AUTOPILOT"]
        return value == "1" || value == "true"
    }

    /// Стратегия бота по флагам запуска или окружению.
    static var strategyByLaunch: BotStrategy {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-autopilot-strategy"),
           index + 1 < arguments.count,
           let strategy = BotStrategy(rawValue: arguments[index + 1]) {
            return strategy
        }
        if let raw = ProcessInfo.processInfo.environment["GAMECAT_AUTOPILOT_STRATEGY"],
           let strategy = BotStrategy(rawValue: raw) {
            return strategy
        }
        return .careful
    }

    /// Включён ли автопилот.
    var isEnabled: Bool

    /// Стратегия бота.
    let strategy: BotStrategy

    /// Как часто автопилот нажимает, с.
    private let interval: Double

    /// Сколько осталось до следующего нажатия, с.
    private var timer: Double = 0

    init(enabled: Bool? = nil, strategy: BotStrategy? = nil) {
        isEnabled = enabled ?? Autopilot.isEnabledByLaunch
        self.strategy = strategy ?? Autopilot.strategyByLaunch
        interval = 0.12
    }

    /**
     Такт автопилота: одно решение бота за такт.

     - Parameters:
       - controller: контроллер партии.
       - dt: прошедшее время, с.
     */
    func update(controller: GameController, dt: Double) {
        guard isEnabled else { return }

        // Партии ещё нет: начинаем её, как это делает игрок в меню.
        if controller.state.phase == .menu {
            controller.startNewGame()
            return
        }

        timer -= dt
        guard timer <= 0 else { return }
        timer = interval

        controller.autopilotStrategy = strategy
        controller.autopilotTap()
    }
}
