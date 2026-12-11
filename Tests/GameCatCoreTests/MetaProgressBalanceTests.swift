import XCTest
@testable import GameCatCore

/**
 Баланс старта с открытой комнаты.

 Критерий этапа Э6.5 плана: доля побед человекоподобного бота при старте с
 кладовой и с чердака отличается от доли при старте с кухни не больше чем на
 15 процентных пунктов на одной и той же сложности.

 Если критерий не выполняется, подбирается стартовый опыт кота, а решение
 записывается в `docs/decisions.md`.
 */
final class MetaProgressBalanceTests: XCTestCase {
    /// Сколько партий играем на каждый старт.
    private let seeds: [UInt32] = Array(1...24).map { UInt32($0 * 7919) }

    /// Предел партии, с.
    private let maxSeconds: Double = 300

    /// Доля побед бота при старте с комнаты.
    private func winRate(startingFrom room: RoomId, difficulty: DifficultyId) -> Double {
        let wins = seeds.filter { seed in
            let result = runGame(
                seed: seed,
                maxSeconds: maxSeconds,
                strategy: .human,
                difficulty: difficulty,
                room: room
            )
            return result.outcome == RunOutcome.won
        }
        return Double(wins.count) / Double(seeds.count)
    }

    func testStartRoomsAreBalanced() {
        let kitchen = winRate(startingFrom: .kitchen, difficulty: .normal)
        let pantry = winRate(startingFrom: .pantry, difficulty: .normal)
        let attic = winRate(startingFrom: .attic, difficulty: .normal)

        print("Доля побед: кухня \(kitchen), кладовая \(pantry), чердак \(attic)")

        XCTAssertLessThanOrEqual(
            abs(pantry - kitchen),
            0.15,
            "Старт с кладовой (\(pantry)) слишком отличается от кухни (\(kitchen))"
        )
        XCTAssertLessThanOrEqual(
            abs(attic - kitchen),
            0.15,
            "Старт с чердака (\(attic)) слишком отличается от кухни (\(kitchen))"
        )
    }
}
