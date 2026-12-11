/**
 Баланс: проверка чисел игры прогоном бота.

 Порт `tests/core/balance.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class BalanceTests: XCTestCase {
    /// Отчёт по одной стратегии.
    private func assertSameReport(
        _ first: BalanceReport,
        _ second: BalanceReport,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(first.strategy, second.strategy, file: file, line: line)
        XCTAssertEqual(first.difficulty, second.difficulty, file: file, line: line)
        XCTAssertEqual(first.games, second.games, file: file, line: line)
        XCTAssertEqual(first.winRate, second.winRate, file: file, line: line)
        XCTAssertEqual(first.averageWave, second.averageWave, file: file, line: line)
        XCTAssertEqual(first.averageDeathWave, second.averageDeathWave, file: file, line: line)
        XCTAssertEqual(first.causes, second.causes, file: file, line: line)
        XCTAssertEqual(first.ageWaves, second.ageWaves, file: file, line: line)
        XCTAssertEqual(first.upgrades, second.upgrades, file: file, line: line)
        XCTAssertEqual(first.averageScore, second.averageScore, file: file, line: line)
        XCTAssertEqual(first.averageItemsUsed, second.averageItemsUsed, file: file, line: line)
        XCTAssertEqual(first.wins, second.wins, file: file, line: line)
        XCTAssertEqual(first.losses, second.losses, file: file, line: line)
        XCTAssertEqual(first.timeouts, second.timeouts, file: file, line: line)
        XCTAssertEqual(first.averageSeconds, second.averageSeconds, file: file, line: line)
        XCTAssertEqual(first.averageItemsByRoom, second.averageItemsByRoom, file: file, line: line)
    }

    /// Отчёт содержит долю побед и средние волны.
    func test_отчёт_содержит_долю_побед_и_средние_волны() {
        let report = balanceReport(seeds: [1, 2, 3], maxSeconds: 120, strategy: .careful)
        XCTAssertEqual(report.games, 3)
        XCTAssertGreaterThanOrEqual(report.winRate, 0)
        XCTAssertLessThanOrEqual(report.winRate, 1)
        XCTAssertGreaterThan(report.averageWave, 0)
    }

    /// Отчёт содержит средний счёт.
    func test_отчёт_содержит_средний_счёт() {
        let report = balanceReport(seeds: [1, 2, 3], maxSeconds: 300, strategy: .careful)
        XCTAssertGreaterThan(report.averageScore, 0)
    }

    /// Текст отчёта показывает средний счёт.
    func test_текст_отчёта_показывает_средний_счёт() {
        let text = balanceText(balanceReports(seeds: [1, 2], maxSeconds: 60))
        XCTAssertTrue(text.contains("средний счёт"))
    }

    /// Отчёт по всем стратегиям.
    func test_отчёт_по_всем_стратегиям() {
        let reports = balanceReports(seeds: [1, 2], maxSeconds: 60)
        XCTAssertEqual(reports.count, 3)
        XCTAssertEqual(reports.map(\.strategy), [.passive, .careful, .human])
    }

    /// Текст отчёта читается.
    func test_текст_отчёта_читается() {
        let text = balanceText(balanceReports(seeds: [1, 2], maxSeconds: 60))
        XCTAssertTrue(text.contains("пассивная"))
        XCTAssertTrue(text.contains("осторожная"))
        XCTAssertTrue(text.contains("причины гибели"))
    }

    /// Одно зерно даёт один и тот же отчёт.
    func test_одно_зерно_даёт_один_и_тот_же_отчёт() {
        let first = balanceReport(seeds: [5], maxSeconds: 120, strategy: .human)
        let second = balanceReport(seeds: [5], maxSeconds: 120, strategy: .human)
        assertSameReport(first, second)
    }
}
