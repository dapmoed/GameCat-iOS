/**
 Прогон партий ботом. Раздел дизайна 9.

 Прогон нужен, чтобы проверить баланс: доля побед по стратегиям, на какой
 волне и от чего кот погибает. Партия воспроизводима по зерну: тот же зерно
 даёт тот же результат.
 */
import Foundation

/**
 Исход одной партии: `won`, `lost` или `timeout`.

 В оригинале это строковый союз, поэтому здесь он остаётся строкой: отчёт и
 проверка эталоном сравнивают исход как текст.
 */
public enum RunOutcome {
    /// Кот прошёл партию.
    public static let won = "won"
    /// Кот погиб.
    public static let lost = "lost"
    /// Партия не кончилась за отведённое время.
    public static let timeout = "timeout"
}

/// Что случилось с котом в партии.
public struct RunResult: Sendable {
    /// Исход партии.
    public let outcome: String
    /// На какой волне партия кончилась.
    public let wave: Int
    /// Возраст кота.
    public let age: CatAge
    /// Остаток здоровья.
    public let health: Double
    /// Остаток сытости.
    public let hunger: Double
    /// Сколько врагов съедено.
    public let kills: Int
    /// Сколько предметов взято.
    public let itemsUsed: Int
    /// Сколько вещей взято в каждой комнате.
    public let itemsByRoom: [RoomId: Int]
    /// Уровни улучшений.
    public let upgrades: [String: Int]
    /// На какой волне кот стал подростком, взрослым и пожилым.
    public let ageWaves: [CatAge: Double]
    /// От чего кот погиб: голод, яд или укусы.
    public let cause: String
    /// Сколько секунд длилась партия.
    public let seconds: Double
    /// Сколько очков набрано в партии.
    public let score: Double

    public init(
        outcome: String,
        wave: Int,
        age: CatAge,
        health: Double,
        hunger: Double,
        kills: Int,
        itemsUsed: Int,
        itemsByRoom: [RoomId: Int],
        upgrades: [String: Int],
        ageWaves: [CatAge: Double],
        cause: String,
        seconds: Double,
        score: Double
    ) {
        self.outcome = outcome
        self.wave = wave
        self.age = age
        self.health = health
        self.hunger = hunger
        self.kills = kills
        self.itemsUsed = itemsUsed
        self.itemsByRoom = itemsByRoom
        self.upgrades = upgrades
        self.ageWaves = ageWaves
        self.cause = cause
        self.seconds = seconds
        self.score = score
    }
}

/// Итог по серии партий.
public struct RunSummary: Sendable {
    /// Сколько партий сыграно.
    public let games: Int
    /// Сколько побед.
    public let wins: Int
    /// Сколько поражений.
    public let losses: Int
    /// Сколько партий не кончились за отведённое время.
    public let timeouts: Int
    /// Доля побед, 0..1.
    public let winRate: Double
    /// Средняя волна, на которой кот погиб.
    public let averageDeathWave: Double
    /// Средняя волна партии.
    public let averageWave: Double
    /// Сколько раз кот погиб от каждой причины.
    public let causes: [String: Int]
    /// На какой волне в среднем кот становился подростком, взрослым и пожилым.
    public let ageWaves: [CatAge: Double]
    /// Суммарные уровни улучшений.
    public let upgrades: [String: Int]
    /// Средний счёт за партию.
    public let averageScore: Double
    /// Среднее число подобранных вещей.
    public let averageItemsUsed: Double
    /// Средняя длительность партии, с.
    public let averageSeconds: Double
    /// Среднее число вещей по комнатам.
    public let averageItemsByRoom: [RoomId: Double]

    public init(
        games: Int,
        wins: Int,
        losses: Int,
        timeouts: Int,
        winRate: Double,
        averageDeathWave: Double,
        averageWave: Double,
        causes: [String: Int],
        ageWaves: [CatAge: Double],
        upgrades: [String: Int],
        averageScore: Double,
        averageItemsUsed: Double,
        averageSeconds: Double,
        averageItemsByRoom: [RoomId: Double]
    ) {
        self.games = games
        self.wins = wins
        self.losses = losses
        self.timeouts = timeouts
        self.winRate = winRate
        self.averageDeathWave = averageDeathWave
        self.averageWave = averageWave
        self.causes = causes
        self.ageWaves = ageWaves
        self.upgrades = upgrades
        self.averageScore = averageScore
        self.averageItemsUsed = averageItemsUsed
        self.averageSeconds = averageSeconds
        self.averageItemsByRoom = averageItemsByRoom
    }
}

/// Как часто бот думает, с: осторожный и пассивный думают чаще.
private let THINK_INTERVAL: Double = 0.2

/// С какой вероятностью человекоподобный бот промахивается, дизайн 9.
private let MISS_CHANCE: Double = 0.1

/**
 Партия, сыгранная ботом.

 `maxSeconds` — предел партии: если он reached, исход «timeout».
 */
public func runGame(
    seed: UInt32,
    maxSeconds: Double,
    strategy: BotStrategy = .careful,
    difficulty: DifficultyId = DEFAULT_DIFFICULTY.id,
    room: RoomId? = nil,
    permanentUpgrades: [String: Int] = [:]
) -> RunResult {
    let state = createGameState(seed: seed, difficulty: difficulty)

    // Постоянные улучшения профиля пишутся в партию теми же полями, что и
    // партийные: они занимают место в лимите уровней.
    for (id, level) in permanentUpgrades where level > 0 {
        state.upgrades[id] = level
    }

    if let room {
        startRoomWithAge(state, room)
    } else {
        startWave(state, 1)
    }

    let rng = gameRng(state)
    let maxSteps = Int((maxSeconds / STEP).rounded(.down))
    var nextThink: Double = 0
    let checkedDecor = Set<Int>()
    var ageWaves: [CatAge: Double] = [:]
    var age = state.cat.age

    for _ in 0..<maxSteps {
        if state.phase == .won || state.phase == .lost { break }

        if state.phase == .upgrade || state.time >= nextThink {
            nextThink = state.time + thinkInterval(strategy, rng)
            let actions = botActions(state, strategy, TARGET_LIMIT, checkedDecor)
            for action in actions {
                // Человекоподобный бот иногда промахивается.
                let miss = strategy == .human && isAimAction(action) && !rng.chance(1 - MISS_CHANCE)
                if isUpgradeAction(action) || !miss {
                    applyBotAction(state, action, checkedDecor)
                }
            }
        }

        advance(state, STEP)

        // Кот повзрослел: запоминаем волну.
        if state.cat.age != age {
            age = state.cat.age
            ageWaves[age] = Double(state.wave.number)
        }
    }

    return RunResult(
        outcome: state.phase == .won ? RunOutcome.won : (state.phase == .lost ? RunOutcome.lost : RunOutcome.timeout),
        wave: state.wave.number,
        age: state.cat.age,
        health: (state.cat.health + 0.5).rounded(.down),
        hunger: (state.cat.hunger + 0.5).rounded(.down),
        kills: state.stats.kills,
        itemsUsed: state.stats.itemsUsed,
        itemsByRoom: state.itemsByRoom,
        upgrades: state.upgrades,
        ageWaves: ageWaves,
        // Причина гибели пишется в партию ядром: отчёт и штраф за яд считают
        // одно и то же.
        cause: state.stats.deathCause?.rawValue ?? "—",
        seconds: (state.time * 10 + 0.5).rounded(.down) / 10,
        score: scoreBreakdown(state).total
    )
}

/// Серия партий по разным зёрнам.
public func runMany(
    seeds: [UInt32],
    maxSeconds: Double,
    strategy: BotStrategy = .careful,
    difficulty: DifficultyId = DEFAULT_DIFFICULTY.id
) -> RunSummary {
    let results = seeds.map { runGame(seed: $0, maxSeconds: maxSeconds, strategy: strategy, difficulty: difficulty) }

    let wins = results.filter { $0.outcome == RunOutcome.won }.count
    let losses = results.filter { $0.outcome == RunOutcome.lost }.count
    let timeouts = results.filter { $0.outcome == RunOutcome.timeout }.count

    let deaths = results.filter { $0.outcome == RunOutcome.lost }
    var causes: [String: Int] = [:]
    for result in deaths {
        causes[result.cause, default: 0] += 1
    }

    var upgrades: [String: Int] = [:]
    for result in results {
        for (id, level) in result.upgrades {
            upgrades[id, default: 0] += level
        }
    }

    let average = { (values: [Double]) -> Double in
        values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }

    // На какой волне кот взрослел: среднее по партиям.
    var ageWaves: [CatAge: Double] = [:]
    for age in [CatAge.teen, .adult, .senior] {
        let waves = results.compactMap { $0.ageWaves[age] }
        if !waves.isEmpty { ageWaves[age] = average(waves) }
    }

    return RunSummary(
        games: results.count,
        wins: wins,
        losses: losses,
        timeouts: timeouts,
        winRate: results.isEmpty ? 0 : Double(wins) / Double(results.count),
        averageDeathWave: average(deaths.map { Double($0.wave) }),
        averageWave: average(results.map { Double($0.wave) }),
        causes: causes,
        ageWaves: ageWaves,
        upgrades: upgrades,
        averageScore: average(results.map { $0.score }),
        averageItemsUsed: average(results.map { Double($0.itemsUsed) }),
        averageSeconds: average(results.map { $0.seconds }),
        averageItemsByRoom: [
            .kitchen: average(results.map { Double($0.itemsByRoom[.kitchen] ?? 0) }),
            .pantry: average(results.map { Double($0.itemsByRoom[.pantry] ?? 0) }),
            .attic: average(results.map { Double($0.itemsByRoom[.attic] ?? 0) }),
        ]
    )
}

/// Применяет решение бота к партии.
private func applyBotAction(_ state: GameState, _ action: BotAction, _ checkedDecor: Set<Int>) {
    switch action {
    case .target(let enemyId):
        _ = requestTarget(state, enemyId)
    case .item(let itemId):
        guard let item = state.items.first(where: { $0.id == itemId }) else { return }
        let hit = targetAt(state, item.x, item.y)
        if case .item(let hitItemId) = hit, hitItemId == item.id {
            _ = applyItem(state, item.id)
        }
    case .ability(let kind, let enemyId):
        switch kind {
        case .yell:
            _ = useYell(state)
        case .laser:
            _ = useLaser(state)
        case .ball:
            if let enemyId { _ = useBall(state, enemyId) }
        }
    case .upgrade(let id):
        _ = chooseRoomUpgrade(state, id)
    }
}

/// Интервал между решениями: человекоподобный бот думает медленнее.
private func thinkInterval(_ strategy: BotStrategy, _ rng: BoundRng) -> Double {
    if strategy == .human { return rng.range(0.8, 1.3) }
    if strategy == .careful { return 0.8 }
    return THINK_INTERVAL
}

/// Действие, в котором бот целится: промах возможен только здесь.
private func isAimAction(_ action: BotAction) -> Bool {
    switch action {
    case .target, .item: return true
    case .ability, .upgrade: return false
    }
}

/// Выбор улучшения: его промахнуть нельзя.
private func isUpgradeAction(_ action: BotAction) -> Bool {
    if case .upgrade = action { return true }
    return false
}
