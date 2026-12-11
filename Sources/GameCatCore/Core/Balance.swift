/**
 Баланс: прогон стратегий и отчёт. Раздел дизайна 9.

 Отчёт нужен, чтобы проверить числа игры: долю побед по стратегиям, на какой
 волне кот взрослеет и от чего погибает.
 */
import Foundation

/// Отчёт по одной стратегии.
public struct BalanceReport: Sendable {
    /// Стратегия.
    public let strategy: BotStrategy
    /// Сложность партии.
    public let difficulty: DifficultyId
    /// Сколько партий сыграно.
    public let games: Int
    /// Доля побед, 0..1.
    public let winRate: Double
    /// Средняя волна партии.
    public let averageWave: Double
    /// Средняя волна гибели.
    public let averageDeathWave: Double
    /// Причины гибели и их число.
    public let causes: [String: Int]
    /// На какой волне кот становился подростком, взрослым и пожилым.
    public let ageWaves: [CatAge: Double]
    /// Сколько раз брали каждое улучшение.
    public let upgrades: [String: Int]
    /// Средний счёт за партию.
    public let averageScore: Double
    /// Среднее число подобранных вещей.
    public let averageItemsUsed: Double
    /// Сколько побед.
    public let wins: Int
    /// Сколько поражений.
    public let losses: Int
    /// Сколько партий не кончились за отведённое время.
    public let timeouts: Int
    /// Средняя длительность партии, с.
    public let averageSeconds: Double
    /// Среднее число вещей по комнатам.
    public let averageItemsByRoom: [RoomId: Double]

    public init(
        strategy: BotStrategy,
        difficulty: DifficultyId,
        games: Int,
        winRate: Double,
        averageWave: Double,
        averageDeathWave: Double,
        causes: [String: Int],
        ageWaves: [CatAge: Double],
        upgrades: [String: Int],
        averageScore: Double,
        averageItemsUsed: Double,
        wins: Int,
        losses: Int,
        timeouts: Int,
        averageSeconds: Double,
        averageItemsByRoom: [RoomId: Double]
    ) {
        self.strategy = strategy
        self.difficulty = difficulty
        self.games = games
        self.winRate = winRate
        self.averageWave = averageWave
        self.averageDeathWave = averageDeathWave
        self.causes = causes
        self.ageWaves = ageWaves
        self.upgrades = upgrades
        self.averageScore = averageScore
        self.averageItemsUsed = averageItemsUsed
        self.wins = wins
        self.losses = losses
        self.timeouts = timeouts
        self.averageSeconds = averageSeconds
        self.averageItemsByRoom = averageItemsByRoom
    }
}

/// Все стратегии, которые прогоняются.
public let STRATEGIES: [BotStrategy] = BotStrategy.allCases

/// Названия стратегий по-русски.
private let STRATEGY_NAMES: [BotStrategy: String] = [
    .passive: "пассивная",
    .careful: "осторожная",
    .human: "человекоподобная",
]

/// Отчёт по одной стратегии.
public func balanceReport(
    seeds: [UInt32],
    maxSeconds: Double,
    strategy: BotStrategy,
    difficulty: DifficultyId = DEFAULT_DIFFICULTY.id
) -> BalanceReport {
    let summary = runMany(seeds: seeds, maxSeconds: maxSeconds, strategy: strategy, difficulty: difficulty)
    return BalanceReport(
        strategy: strategy,
        difficulty: difficulty,
        games: summary.games,
        winRate: summary.winRate,
        averageWave: summary.averageWave,
        averageDeathWave: summary.averageDeathWave,
        causes: summary.causes,
        ageWaves: summary.ageWaves,
        upgrades: summary.upgrades,
        averageScore: summary.averageScore,
        averageItemsUsed: summary.averageItemsUsed,
        wins: summary.wins,
        losses: summary.losses,
        timeouts: summary.timeouts,
        averageSeconds: summary.averageSeconds,
        averageItemsByRoom: summary.averageItemsByRoom
    )
}

/// Отчёт по всем стратегиям на одной сложности.
public func balanceReports(
    seeds: [UInt32],
    maxSeconds: Double,
    strategies: [BotStrategy] = STRATEGIES,
    difficulty: DifficultyId = DEFAULT_DIFFICULTY.id
) -> [BalanceReport] {
    strategies.map {
        balanceReport(seeds: seeds, maxSeconds: maxSeconds, strategy: $0, difficulty: difficulty)
    }
}

/**
 Текстовый отчёт: доли побед, средние волны и причины гибели.

 Сложность печатается отдельным столбцом: по нему видно, что лёгкая партия
 выигрывается чаще обычной, а сложная — реже.
 */
public func balanceText(_ reports: [BalanceReport]) -> String {
    var lines: [String] = []
    lines.append("Игр на стратегию: \(reports.first?.games ?? 0)")
    lines.append("")
    lines.append(
        "сложность        стратегия          доля побед  средняя волна  волна гибели  средний счёт  собрано  возраст (волны)"
    )
    for report in reports {
        let ages = [CatAge.teen, .adult, .senior]
            .map { age -> String in
                guard let wave = report.ageWaves[age] else { return "—" }
                return fixed(wave, 1)
            }
            .joined(separator: " / ")
        let line =
            padEnd(DIFFICULTIES.name(report.difficulty), 18)
            + " " + padEnd(STRATEGY_NAMES[report.strategy] ?? report.strategy.rawValue, 18)
            + " " + padStart(fixed(report.winRate * 100, 0), 6) + " %"
            + "  " + padStart(fixed(report.averageWave, 1), 12)
            + "  " + padStart(fixed(report.averageDeathWave, 1), 12)
            + "  " + padStart(fixed(report.averageScore, 0), 12)
            + "  " + padStart(fixed(report.averageItemsUsed, 1), 7)
            + "  " + ages
        lines.append(line)
    }

    lines.append("")
    lines.append("победы / поражения / таймауты · средние секунды · находки кухня / кладовая / чердак:")
    for report in reports {
        lines.append(
            "\(DIFFICULTIES.name(report.difficulty)), \(STRATEGY_NAMES[report.strategy] ?? report.strategy.rawValue): "
                + "\(report.wins)/\(report.losses)/\(report.timeouts) · "
                + "\(fixed(report.averageSeconds, 1)) с · "
                + "\(fixed(report.averageItemsByRoom[.kitchen] ?? 0, 1))/"
                + "\(fixed(report.averageItemsByRoom[.pantry] ?? 0, 1))/"
                + "\(fixed(report.averageItemsByRoom[.attic] ?? 0, 1))"
        )
    }
    lines.append("")
    lines.append("причины гибели:")
    for report in reports {
        let causes = sortedCauses(report.causes)
            .map { "\($0.cause) — \($0.count)" }
            .joined(separator: ", ")
        lines.append(
            "\(DIFFICULTIES.name(report.difficulty)), \(STRATEGY_NAMES[report.strategy] ?? report.strategy.rawValue): \(causes.isEmpty ? "—" : causes)"
        )
    }
    return lines.joined(separator: "\n")
}

/// Причины гибели по убыванию числа: при равных числах порядок по названию.
private func sortedCauses(_ causes: [String: Int]) -> [(cause: String, count: Int)] {
    var entries: [(cause: String, count: Int)] = []
    for (cause, count) in causes {
        entries.append((cause: cause, count: count))
    }
    entries.sort { lhs, rhs in
        if lhs.count == rhs.count { return lhs.cause < rhs.cause }
        return lhs.count > rhs.count
    }
    return entries
}

/// Число с заданным числом знаков после запятой: как toFixed в TS.
private func fixed(_ value: Double, _ digits: Int) -> String {
    guard value.isFinite else { return "0" }
    let factor = pow(10.0, Double(digits))
    let scaled = (value * factor + 0.5).rounded(.down)
    if scaled < 0 {
        let magnitude = Int((-scaled).rounded(.down))
        return "-" + String(format: "%.\(digits)f", Double(magnitude) / factor)
    }
    return String(format: "%.\(digits)f", scaled / factor)
}

/// Строка дополнена пробелами справа до нужной длины.
private func padEnd(_ text: String, _ width: Int) -> String {
    text.count >= width ? text : text + String(repeating: " ", count: width - text.count)
}

/// Строка дополнена пробелами слева до нужной длины.
private func padStart(_ text: String, _ width: Int) -> String {
    text.count >= width ? text : String(repeating: " ", count: width - text.count) + text
}
