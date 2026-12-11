/**
 Поиск: стратегии бота ищут вещи и собирают отчёт о партии.

 Порт `tests/core/search-bot.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class SearchBotTests: XCTestCase {
    /// Пассивная стратегия не собирает вещи и не побеждает.
    func test_пассивная_стратегия_не_собирает_вещи_и_не_побеждает() {
        let result = runGame(seed: 1, maxSeconds: 120, strategy: .passive)
        XCTAssertEqual(result.itemsUsed, 0)
        XCTAssertNotEqual(result.outcome, RunOutcome.won)
    }

    /// Осторожная стратегия ищет вещи независимо от сытости.
    func test_осторожная_стратегия_ищет_вещи_независимо_от_сытости() {
        let result = runGame(seed: 1, maxSeconds: 300, strategy: .careful, difficulty: .easy)
        XCTAssertGreaterThan(result.itemsUsed, 15)
    }

    /// Отчёт сохраняет находки по комнатам и длительность.
    func test_отчёт_сохраняет_находки_по_комнатам_и_длительность() {
        let result = runGame(seed: 1, maxSeconds: 300, strategy: .careful, difficulty: .easy)
        let total = result.itemsByRoom.values.reduce(0, +)
        XCTAssertEqual(total, result.itemsUsed)
        XCTAssertGreaterThan(result.seconds, 0)
    }
}
