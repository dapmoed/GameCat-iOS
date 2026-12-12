/**
 Комнаты используют номера волн 1, 6 и 11 для настройки противников.
 Состав повторяется до сбора 15 вещей. После выбора улучшения начинается
 следующая комната. Зачистка врагов для перехода не требуется.
 */
import Foundation

/// Комната волны: кухня, потом кладовая, потом чердак.
public func waveRoom(_ wave: Int) -> RoomId {
    for room in WAVES.rooms {
        if wave >= room.from && wave <= room.to { return room.id }
    }
    return WAVES.rooms[WAVES.rooms.count - 1].id
}

/// Название комнаты волны.
public func waveRoomName(_ wave: Int) -> String {
    ROOM_NAMES.name(waveRoom(wave))
}

/// Сколько врагов в волне.
public func waveEnemyCount(_ wave: Int) -> Int {
    WAVES.enemyCount(Double(wave))
}

/**
 Сколько врагов в волне при сложности партии.

 Сложность меняет число врагов: на лёгкой их меньше, на сложной больше.

 - Parameters:
   - state: партия.
   - wave: номер волны.
 */
public func waveEnemyCountFor(_ state: GameState, _ wave: Int) -> Int {
    Int(difficultyEnemyCount(state.difficulty, wave))
}

/// Состав волны: список видов врагов.
public func waveComposition(_ state: GameState, _ wave: Int) -> [EnemyKind] {
    let room = waveRoom(wave)
    let mix = WAVES.mix[room] ?? WaveMix(mouse: 0, cockroach: 0, poison: 0)
    let total = waveEnemyCountFor(state, wave)
    let rng = gameRng(state)

    let poisonShare = mix.poison
    let buffShare = effectiveBuffShare(state)

    let poisonCount = roundHalfUp(Double(total) * poisonShare / 100)
    let rest = total - poisonCount

    // Ядовитые делятся между мышью и тараканом в тех же долях, что и обычные.
    let mouseShare = mix.mouse / (mix.mouse + mix.cockroach)
    let mouseCount = roundHalfUp(Double(rest) * mouseShare)
    let cockroachCount = rest - mouseCount

    // Враги с баффами заменяют обычных: мышь-разгон и золотая мышь — мышь,
    // таракан-сытость — таракана.
    let buffCount = roundHalfUp(Double(total) * buffShare)
    let cockroachShare = Double(cockroachCount) / Double(mouseCount + cockroachCount)
    let buffCockroach = min(cockroachCount, roundHalfUp(Double(buffCount) * cockroachShare))
    let buffMouse = min(mouseCount, buffCount - buffCockroach)

    var kinds: [EnemyKind] = []
    for _ in 0..<(mouseCount - buffMouse) { kinds.append(.mouse) }
    for _ in 0..<(cockroachCount - buffCockroach) { kinds.append(.cockroach) }
    for _ in 0..<buffMouse {
        kinds.append(rng.chance(0.5) ? .boostMouse : .goldMouse)
    }
    for _ in 0..<buffCockroach { kinds.append(.fullCockroach) }

    let poisonMouse = roundHalfUp(Double(poisonCount) * mouseShare)
    for _ in 0..<poisonMouse { kinds.append(.poisonMouse) }
    for _ in 0..<(poisonCount - poisonMouse) { kinds.append(.poisonCockroach) }

    // Перемешиваем состав: порядок появления случаен.
    var index = kinds.count - 1
    while index > 0 {
        let j = rng.int(0, index)
        kinds.swapAt(index, j)
        index -= 1
    }
    return kinds
}

/// Начинает волну: объявление, потом бой.
public func startWave(_ state: GameState, _ wave: Int) {
    if state.routeStart == nil {
        state.routeStart = state.stats.itemsUsed == 0 ? waveRoom(wave) : state.startingRoom
    }
    state.lowestDifficulty = state.difficulty
    state.roomEnemyScore = 0
    state.enemies = []
    state.projectiles = []
    state.cat.targetQueue = []
    state.cat.currentTarget = nil
    state.cat.lungePhase = .idle
    state.cat.lungeTimer = 0
    state.cat.biteTimer = 0
    state.cat.laserTarget = nil
    state.cat.x = SCREEN.catX
    state.wave = WaveState(number: wave, room: waveRoom(wave))
    state.cat.y = state.homeY
    state.wave.total = waveEnemyCountFor(state, wave)
    state.wave.nextSpawnIn = WAVES.spawnInterval(Double(wave))
    state.wave.introTimer = WAVES.introTime
    state.wave.composition = waveComposition(state, wave)
    state.phase = .intro
    spawnItemsForWave(state)
    state.stats.poisonEatenInWave = 0
}

/// Следующая волна: вызывается после выбора улучшения.
public func startNextWave(_ state: GameState) {
    guard state.phase == .upgrade, state.roomUpgradeSelected else { return }
    guard let next = Campaign.next(state.wave.room) else { return }
    startWave(state, Campaign.rule(next).wave)
}

/// Проверка зачистки исходного состава. Переход комнаты определяет applyItem.
public func waveFinished(_ state: GameState) -> Bool {
    if state.wave.spawned < state.wave.total { return false }
    if state.wave.eaten < state.wave.total { return false }
    // Крыса не входит в счёт врагов волны, но зачистить её тоже нужно.
    return !bossAlive(state)
}

/// Обновляет вступление и появление врагов.
public func updateWaves(_ state: GameState, _ dt: Double) {
    if state.phase == .intro {
        state.wave.introTimer -= dt
        if state.wave.introTimer <= 0 {
            state.phase = .fight
            state.lastFindOrHintAt = state.time
            // Первый враг появляется сразу, дальше — через интервал волны.
            state.wave.nextSpawnIn = 0
        }
        return
    }

    guard state.phase == .fight else { return }

    let rule = Campaign.rule(state.wave.room)
    let difficultyDelta = difficultyOffset(state.difficulty)
    // В перспективных комнатах путь от мебели до ковра короче.
    let limit = (state.artwork == nil ? rule.enemyLimit : min(3, rule.enemyLimit)) + difficultyDelta
    let ordinaryCount = state.enemies.filter { $0.kind != WAVES.boss.kind }.count
    state.wave.nextSpawnIn -= dt
    if state.wave.nextSpawnIn <= 0 {
        if ordinaryCount < limit { spawnWaveEnemy(state) }
        // Не копим очередь выходов, пока поле заполнено.
        state.wave.nextSpawnIn = state.artwork == nil ? rule.interval : rule.interval + 1.5
    }
    if shouldSpawnBoss(state) { _ = spawnBoss(state) }
}

/// Сколько врагов сложность добавляет к лимиту поля.
private func difficultyOffset(_ difficulty: DifficultyId) -> Int {
    switch difficulty {
    case .easy: return -1
    case .normal: return 0
    case .hard: return 1
    }
}

/// Появляется следующий враг волны: из-под мебели, вид по составу.
private func spawnWaveEnemy(_ state: GameState) {
    let kinds = state.wave.composition
    if kinds.isEmpty { return }
    let kind = kinds[state.wave.spawned % kinds.count]
    let rng = gameRng(state)
    let place = randomSpawnPlace(rng, state.wave.room, kind, artwork: state.artwork)
    guard let place else { return }
    _ = spawnEnemy(state, kind, place.x, place.y, edge: place.edge, rail: place.rail)
    state.wave.spawned += 1
}

/// Math.round в TS: округление к ближайшему целому, половина — вверх.
private func roundHalfUp(_ value: Double) -> Int {
    Int((value + 0.5).rounded(.down))
}
