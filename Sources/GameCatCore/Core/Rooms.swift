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
    startWave(state, roomFirstWave(room))
}

/// Возраст кота при старте с комнаты.
public func startAge(for room: RoomId) -> CatAge {
    switch room {
    case .kitchen: return .kitten
    case .pantry: return .teen
    case .attic: return .adult
    }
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
    startWave(state, roomFirstWave(room))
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
        total: 15,
        foundInRun: state.stats.itemsUsed,
        totalInRun: 45
    )
}

/// Таймер подсказки использует игровое время и не работает на паузе.
public func updateRoomHint(_ state: GameState) {
    if state.hintItemId != nil && state.time - state.hintStartedAt >= 2 {
        state.hintItemId = nil
    }
    if state.items.isEmpty || state.items.count > 3 || state.hintItemId != nil { return }
    let interval = hintInterval(state)
    if state.time - state.lastFindOrHintAt < interval { return }
    state.hintItemId = state.items[0].id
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

/// Первая волна комнаты: кухня — 1, кладовая — 6, чердак — 11.
private func roomFirstWave(_ room: RoomId) -> Int {
    switch room {
    case .kitchen: return 1
    case .pantry: return 6
    case .attic: return 11
    }
}
