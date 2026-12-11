import XCTest
@testable import GameCatCore

/**
 Производительность ядра.

 Шаг правил должен укладываться в кадр: при шаге 1/60 с на кадр приходится
 16,7 мс, а на шаг ядра планируется не больше 0,2 мс — тогда на телефоне
 остаётся время на отрисовку.
 */
final class PerformanceTests: XCTestCase {
    func testStepIsFastEnough() {
        let state = createGameState(seed: 42, difficulty: .normal)
        startWave(state, 1)

        // Прогрев: первые шаги включают создание волны.
        for _ in 0..<120 {
            advance(state, 1.0 / 60.0)
        }

        let steps = 6000
        let start = DispatchTime.now().uptimeNanoseconds
        for _ in 0..<steps {
            advance(state, 1.0 / 60.0)
        }
        let elapsed = DispatchTime.now().uptimeNanoseconds - start
        let perStep = Double(elapsed) / Double(steps) / 1_000_000

        print("Шаг ядра: \(perStep.formatted(.number.precision(.fractionLength(4)))) мс")
        XCTAssertLessThan(perStep, 0.2, "Шаг ядра слишком медленный: \(perStep) мс")
    }
}
