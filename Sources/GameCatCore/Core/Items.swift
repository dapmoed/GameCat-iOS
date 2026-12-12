/** Находки комнаты: раскладка, подбор, награда и переход. */

/** Убирает все вещи волны: комната начинается заново. */
public func clearWaveItems(_ state: GameState) {
    state.items = []
}

/**
 Пятнадцать мест комнаты и пятнадцать разных вещей на них.

 Места зафиксированы, а набор вещей на местах меняется от партии к партии:
 так поиск каждый раз выглядит по-своему, но внутри комнаты две одинаковые
 вещи не встречаются никогда.
 */
public func spawnItemsForWave(_ state: GameState) {
    clearWaveItems(state)
    state.roomFound = 0
    state.roomOffer = []
    state.roomUpgradeSelected = false
    state.hintItemId = nil
    state.lastFindOrHintAt = state.time
    let room = state.wave.room
    state.previousHintID = nil
    state.searchKeys = nil
    let roomSeed = roomSeedValue(room)
    let rng = Rng(seed: state.seed ^ (roomSeed &* 0x9e3779b9))
    var kinds = FINDS.roomFinds[room] ?? []
    if let art = state.artwork {
        // The illustration stays fixed. Only the list changes. This RNG never consumes combat draws.
        var candidates = art.items
        for i in stride(from: candidates.count - 1, to: 0, by: -1) {
            candidates.swapAt(i, rng.int(0, i))
        }
        let targets = candidates.prefix(kinds.count)
        state.searchKeys = targets.map(\.key)
        for (object, reward) in zip(targets, kinds) {
            let item = ItemState(id: state.nextItemId, kind: reward, room: room,
                                 x: Double(object.x), y: Double(object.y))
            item.objectKey = object.key
            state.items.append(item)
            state.nextItemId += 1
        }
        return
    }
    if kinds.count > 1 {
        for i in stride(from: kinds.count - 1, to: 0, by: -1) {
            let j = rng.int(0, i)
            kinds.swapAt(i, j)
        }
    }
    let spots = FINDS.spots[room] ?? []
    for (index, spot) in spots.enumerated() {
        guard index < kinds.count else { break }
        let item = ItemState(
            id: state.nextItemId,
            kind: kinds[index],
            room: room,
            x: spot.x * 2,
            y: spot.y * 2
        )
        state.nextItemId += 1
        state.items.append(item)
    }
}

/// Находка под точкой нажатия: самая близкая к ней.
public func tapItem(_ state: GameState, _ x: Double, _ y: Double) -> ItemState? {
    if state.phase != .fight { return nil }
    if let art = state.artwork {
        guard let object = art.object(x,y) else { return nil }
        return state.items.first { $0.objectKey == object.key }
    }
    var best: ItemState? = nil
    var bestDistance: Double = SCREEN.itemHitRadius
    for item in state.items {
        let dx = item.x - x
        let dy = item.y - y
        let distance = jsHypot(dx, dy)
        if distance <= bestDistance {
            best = item
            bestDistance = distance
        }
    }
    return best
}

/// Подбор и завершение комнаты выполняются атомарно.
public func applyItem(_ state: GameState, _ id: Int) -> FindDef? {
    if state.phase != .fight || state.cat.health <= 0 { return nil }
    guard let index = state.items.firstIndex(where: { $0.id == id }) else { return nil }
    let item = state.items[index]
    guard let def = FINDS.def(item.kind) else { return nil }
    feedCat(state, def.hunger)
    healCat(state, def.health)
    if let buff = def.buff {
        addBuff(
            state,
            BuffState(
                kind: buff.kind,
                strength: buff.strength,
                until: state.time + buff.duration
            )
        )
    }
    state.cat.xp += xpGain(state, 60)
    updateAge(state)
    state.items.remove(at: index)
    state.stats.itemsUsed += 1
    state.roomFound += 1
    state.itemsByRoom[state.wave.room, default: 0] += 1
    if shouldSpawnBoss(state) { _ = spawnBoss(state) }
    state.hintItemId = nil
    state.lastFindOrHintAt = state.time
    if state.roomFound == Campaign.rule(state.wave.room).goal {
        state.stats.wavesCleared += 1
        state.phase = Campaign.next(state.wave.room) == nil ? .won : .upgrade
        if state.phase == .upgrade {
            state.roomOffer = offerUpgrades(state).map { $0.id }
        }
    }
    if let key = item.objectKey, let object = state.artwork?.items.first(where: { $0.key == key }) {
        return FindDef(kind: key, name: object.name, room: item.room, hunger: def.hunger, health: def.health, buff: def.buff)
    }
    return def
}

/// Вид находки по её идентификатору.
public func findKindOf(_ state: GameState, _ id: Int) -> FindKind? {
    state.items.first { $0.id == id }?.kind
}

/// Номер комнаты в зерне раскладки: кухня — 1, кладовая — 2, чердак — 3.
private func roomSeedValue(_ room: RoomId) -> UInt32 {
    switch room {
    case .kitchen: return 1
    case .pantry: return 2
    case .attic: return 3
    case .library: return 4
    case .workshop: return 5
    case .greenhouse: return 6
    }
}
