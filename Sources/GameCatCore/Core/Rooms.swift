/**
 Комнаты: начало комнаты, прогресс находок и подсказка. Раздел дизайна 6.4, 6.5.
 */
import Foundation

/// Прогресс находок в комнате.
public struct RoomProgress: Sendable {
    /// Комната.
    public let room: RoomId
    /// Сколько вещей найдено в комнате.
    public let found: Int
    /// Сколько вещей в комнате всего.
    public let total: Int
    /// Сколько вещей взято за партию.
    public let foundInRun: Int
    /// Сколько вещей в игре всего.
    public let totalInRun: Int

    public init(room: RoomId, found: Int, total: Int, foundInRun: Int, totalInRun: Int) {
        self.room = room
        self.found = found
        self.total = total
        self.foundInRun = foundInRun
        self.totalInRun = totalInRun
    }
}

/// Поднятая находка: сама вещь со своим содержимым.
public typealias ItemPickup = FindDef

/// Начинает комнату: это первая волна комнаты.
public func startRoom(_ state: GameState, _ room: RoomId) {
    startWave(state, Campaign.rule(room).wave)
}

/// Возраст кота при старте с комнаты.
public func startAge(for room: RoomId) -> CatAge {
    Campaign.rule(room).age
}

/// Опыт кота при старте с комнаты: равен порогу его возраста.
public func startExperience(for room: RoomId) -> Double {
    switch startAge(for: room) {
    case .kitten: return 0
    case .teen: return CAT.xpThresholds.teen
    case .adult: return CAT.xpThresholds.adult
    case .senior: return CAT.xpThresholds.senior
    }
}

/**
 Начинает комнату с нужным возрастом кота.

 Старт с открытой комнаты — это новое в iOS-версии: кот получает возраст по
 комнате, опыт равен порогу этого возраста, улучшений на старте нет.
 */
public func startRoomWithAge(_ state: GameState, _ room: RoomId) {
    state.cat.age = startAge(for: room)
    state.cat.xp = startExperience(for: room)
    startWave(state, Campaign.rule(room).wave)
}

/// Поднимает вещь по её номеру.
public func collectRoomItem(_ state: GameState, _ id: Int) -> ItemPickup? {
    applyItem(state, id)
}

/// Прогресс находок: в комнате и за партию.
public func roomProgress(_ state: GameState) -> RoomProgress {
    RoomProgress(
        room: state.wave.room,
        found: state.roomFound,
        total: Campaign.rule(state.wave.room).goal,
        foundInRun: state.stats.itemsUsed,
        totalInRun: Campaign.route(from: state.startingRoom).reduce(0) { $0 + $1.goal }
    )
}

/// Таймер подсказки использует игровое время и не работает на паузе.
public func updateRoomHint(_ state: GameState) {
    if state.hintItemId != nil && state.time - state.hintStartedAt >= 2 {
        state.hintItemId = nil
    }
    guard !state.items.isEmpty, state.hintItemId == nil else { return }
    let interval = hintInterval(state)
    if state.time - state.lastFindOrHintAt < interval { return }
    let index = state.previousHintID.flatMap { id in state.items.firstIndex { $0.id == id } }
    let candidates = state.items.indices.map { state.items[((index ?? -1) + 1 + $0) % state.items.count] }
    guard let item = candidates.first(where: { targetAt(state, $0.x, $0.y) == .item(id: $0.id) }) else { return }
    state.hintItemId = item.id
    state.previousHintID = item.id
    state.hintStartedAt = state.time
    state.lastFindOrHintAt = state.time
}

/// Выбор допустим ровно один раз и только из показанного предложения.
public func chooseRoomUpgrade(_ state: GameState, _ id: String) -> Bool {
    guard state.phase == .upgrade, state.roomOffer.contains(id) else { return false }
    applyUpgrade(state, id)
    state.roomUpgradeSelected = true
    startNextWave(state)
    return true
}

/// Общий вход для игры и моделирования. Неподдерживаемые уровни не применяются.
public func newRun(seed: UInt32, difficulty: DifficultyId, room: RoomId,
                   permanentUpgrades: [String: Int] = [:], sceneVersion: Int = 1) -> GameState {
    let state = createGameState(seed: seed, difficulty: difficulty)
    state.sceneVersion = sceneVersion
    for id in PermanentUpgrades.ids {
        let count = max(0, min(PermanentUpgrades.limit(id), permanentUpgrades[id] ?? 0))
        for _ in 0..<count { applyUpgrade(state, id) }
    }
    startRoomWithAge(state, room)
    return state
}

extension GameState {
    /// Старые снимки не содержат точки старта. Первая посещённая комната её определяет.
    public var startingRoom: RoomId {
        routeStart ?? RoomId.allCases.first { itemsByRoom[$0, default: 0] > 0 } ?? wave.room
    }

    public var recordKey: String {
        startingRoom.rawValue + "." + (mixedDifficulty == true ? "mixed" : difficulty.rawValue)
    }

    public var roomMedals: Int {
        Campaign.medals(lowestDifficulty ?? difficulty)
    }
}
