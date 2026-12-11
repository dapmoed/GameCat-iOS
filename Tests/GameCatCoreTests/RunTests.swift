/**
 Прогон партий ботом. Раздел дизайна 9.

 Порт `tests/core/run.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class RunTests: XCTestCase {
    /// Два результата партии совпадают во всех полях.
    private func assertSameRun(
        _ first: RunResult,
        _ second: RunResult,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(first.outcome, second.outcome, file: file, line: line)
        XCTAssertEqual(first.wave, second.wave, file: file, line: line)
        XCTAssertEqual(first.age, second.age, file: file, line: line)
        XCTAssertEqual(first.health, second.health, file: file, line: line)
        XCTAssertEqual(first.hunger, second.hunger, file: file, line: line)
        XCTAssertEqual(first.kills, second.kills, file: file, line: line)
        XCTAssertEqual(first.itemsUsed, second.itemsUsed, file: file, line: line)
        XCTAssertEqual(first.itemsByRoom, second.itemsByRoom, file: file, line: line)
        XCTAssertEqual(first.upgrades, second.upgrades, file: file, line: line)
        XCTAssertEqual(first.ageWaves, second.ageWaves, file: file, line: line)
        XCTAssertEqual(first.cause, second.cause, file: file, line: line)
        XCTAssertEqual(first.seconds, second.seconds, file: file, line: line)
        XCTAssertEqual(first.score, second.score, file: file, line: line)
    }

    /// Одно и то же зерно даёт один и тот же результат.
    func test_одно_и_то_же_зерно_даёт_один_и_тот_же_результат() {
        let first = runGame(seed: 123, maxSeconds: 300, strategy: .careful)
        let second = runGame(seed: 123, maxSeconds: 300, strategy: .careful)
        assertSameRun(first, second)
    }

    /// Партия доходит до конца и возвращает состояние.
    func test_партия_доходит_до_конца_и_возвращает_состояние() {
        let result = runGame(seed: 7, maxSeconds: 600, strategy: .careful)
        XCTAssertTrue([RunOutcome.won, RunOutcome.lost, RunOutcome.timeout].contains(result.outcome))
        XCTAssertGreaterThanOrEqual(result.wave, 1)
        XCTAssertGreaterThan(result.seconds, 0)
        XCTAssertGreaterThan(result.kills, 0)
    }

    /// Осторожный бот доходит до старших волн.
    func test_осторожный_бот_доходит_до_старших_волн() {
        let result = runGame(seed: 5, maxSeconds: 900, strategy: .careful)
        XCTAssertGreaterThanOrEqual(result.wave, 5)
    }

    /// Пассивный бот погибает раньше осторожного.
    func test_пассивный_бот_погибает_раньше_осторожного() {
        let passive = runGame(seed: 11, maxSeconds: 900, strategy: .passive)
        let careful = runGame(seed: 11, maxSeconds: 900, strategy: .careful)
        XCTAssertLessThanOrEqual(passive.wave, careful.wave)
    }

    /// Серия партий даёт доли побед в [0, 1].
    func test_серия_партий_даёт_доли_побед_в_нуле_и_единице() {
        let summary = runMany(seeds: [1, 2, 3, 4, 5], maxSeconds: 300, strategy: .careful)
        XCTAssertEqual(summary.games, 5)
        XCTAssertGreaterThanOrEqual(summary.winRate, 0)
        XCTAssertLessThanOrEqual(summary.winRate, 1)
        XCTAssertEqual(summary.wins + summary.losses + summary.timeouts, 5)
    }

    /// Серия партий считает причины гибели.
    func test_серия_партий_считает_причины_гибели() {
        let summary = runMany(seeds: [1, 2, 3, 4, 5, 6], maxSeconds: 300, strategy: .passive)
        let total = summary.causes.values.reduce(0, +)
        XCTAssertEqual(total, summary.losses)
        for count in summary.causes.values {
            XCTAssertGreaterThan(count, 0)
        }
    }

    /// Партия укладывается в отведённое время.
    func test_партия_укладывается_в_отведённое_время() {
        let result = runGame(seed: 3, maxSeconds: 60, strategy: .human)
        XCTAssertLessThanOrEqual(result.seconds, 61)
    }

    /// Бот берёт улучшения и меняет волну.
    func test_бот_берёт_улучшения_и_меняет_волну() {
        let result = runGame(seed: 9, maxSeconds: 900, strategy: .careful)
        XCTAssertGreaterThan(result.upgrades.count, 0)
    }

    /// Партия считает очки.
    func test_партия_считает_очки() {
        let result = runGame(seed: 9, maxSeconds: 900, strategy: .careful)
        XCTAssertGreaterThan(result.score, 0)
    }

    /// Серия партий считает средний счёт.
    func test_серия_партий_считает_средний_счёт() {
        let summary = runMany(seeds: [1, 2, 3, 4, 5], maxSeconds: 300, strategy: .careful)
        XCTAssertGreaterThan(summary.averageScore, 0)
    }
}
