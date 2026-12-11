/**
 Крыса-босс и исход партии. Раздел дизайна 6.5, 6.8.

 Крыса появляется в пятнадцатой волне, когда появилось 60 % её врагов, и не
 входит в формулу числа врагов. Победа — когда волна зачищена, включая
 крысу; поражение — когда здоровье кота упало до нуля.
 */
import Foundation

/// Исход партии.
public enum Outcome: String, CaseIterable, Sendable {
    case playing
    case won
    case lost
}

/// Жива ли ещё крыса.
public func bossAlive(_ state: GameState) -> Bool {
    state.enemies.contains { $0.kind == WAVES.boss.kind }
}

/// Крыса партии, если она ещё жива.
public func bossState(_ state: GameState) -> EnemyState? {
    state.enemies.first { $0.kind == WAVES.boss.kind }
}

/**
 Пора ли выпускать крысу: волна нужна нужная и её враги уже появились
 на нужную долю.
 */
public func shouldSpawnBoss(_ state: GameState) -> Bool {
    if state.wave.room != .attic { return false }
    if state.wave.bossSpawned { return false }
    return state.roomFound >= 10
}

/// Выпускает крысу из-под мебели. Она не входит в счёт врагов волны.
public func spawnBoss(_ state: GameState) -> EnemyState {
    let rng = gameRng(state)
    let place = randomSpawnPlace(rng, state.wave.room, WAVES.boss.kind)
    let boss = spawnEnemy(
        state,
        WAVES.boss.kind,
        place?.x ?? SCREEN.width,
        place?.y ?? SCREEN.height,
        edge: place?.edge,
        rail: place?.rail
    )
    state.wave.bossSpawned = true
    return boss
}

/**
 Исход партии: поражение при нулевом здоровье, победа — когда зачищена
 пятнадцатая волна вместе с крысой.
 */
public func checkOutcome(_ state: GameState) -> Outcome {
    if isDead(state) {
        state.phase = .lost
        clearWaveItems(state)
        // Причина гибели записывается в партию: от неё зависит штраф за яд в
        // очках, и она же показывается в отчёте прогона.
        state.stats.deathCause = deathCause(state)
        return .lost
    }
    if state.phase == .won { return .won }
    return .playing
}

/// Сколько попаданий нужно крысе.
public func bossHits() -> Int {
    ENEMIES.def(WAVES.boss.kind).hits
}
