/**
 Крыса появляется на чердаке после десятой находки.
 Пятнадцатая находка даёт победу, даже если крыса ещё жива.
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

/// Крыса появляется не более одного раза за комнату.
public func shouldSpawnBoss(_ state: GameState) -> Bool {
    guard let threshold = Campaign.rule(state.wave.room).bossAfter else { return false }
    if state.wave.bossSpawned { return false }
    return state.roomFound >= threshold
}

/// Выпускает крысу из-под мебели. Она не входит в счёт врагов волны.
public func spawnBoss(_ state: GameState) -> EnemyState {
    let rng = gameRng(state)
    let place = randomSpawnPlace(rng, state.wave.room, WAVES.boss.kind, artwork: state.artwork)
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

/// Фиксирует гибель кота или возвращает исход, установленный при подборе вещи.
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
