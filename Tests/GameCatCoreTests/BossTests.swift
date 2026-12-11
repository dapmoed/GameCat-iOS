/**
 Крыса-босс, победа и поражение. Раздел дизайна 6.5, 6.8.

 Порт `tests/core/boss.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class BossTests: XCTestCase {
    /// Партия на пятнадцатой волне, в бою.
    private func waveFifteen() -> GameState {
        let state = createGameState(seed: 1)
        startWave(state, 15)
        state.phase = .fight
        return state
    }

    /// Крыса появляется на чердаке после десятой находки.
    func test_крыса_появляется_на_чердаке_после_десятой_находки() {
        let state = waveFifteen()
        state.roomFound = 9
        XCTAssertFalse(shouldSpawnBoss(state))
        state.roomFound = 10
        XCTAssertTrue(shouldSpawnBoss(state))
        state.wave.room = .pantry
        XCTAssertFalse(shouldSpawnBoss(state))
    }

    /// Крыса не входит в счёт врагов волны.
    func test_крыса_не_входит_в_счёт_врагов_волны() {
        let state = waveFifteen()
        let total = state.wave.total
        _ = spawnBoss(state)
        XCTAssertEqual(state.wave.total, total)
        XCTAssertEqual(state.enemies.count, 1)
    }

    /// У крысы пять попаданий.
    func test_у_крысы_пять_попаданий() {
        let state = waveFifteen()
        let boss = spawnBoss(state)
        XCTAssertEqual(boss.hp, ENEMIES.rat.hits)
        XCTAssertEqual(boss.hp, 5)
    }

    /// Крыса появляется один раз.
    func test_крыса_появляется_один_раз() {
        let state = waveFifteen()
        state.wave.spawned = state.wave.total
        _ = spawnBoss(state)
        XCTAssertFalse(shouldSpawnBoss(state))
        XCTAssertEqual(state.enemies.filter { $0.kind == .rat }.count, 1)
    }

    /// Крыса находится среди врагов и остаётся живой.
    func test_крыса_находится_среди_врагов_и_остаётся_живой() {
        let state = waveFifteen()
        _ = spawnBoss(state)
        XCTAssertTrue(bossAlive(state))
        XCTAssertNotNil(bossState(state))
    }

    /// Крыса погибает после пяти попаданий.
    func test_крыса_погибает_после_пяти_попаданий() {
        let state = waveFifteen()
        let boss = spawnBoss(state)
        for _ in 0..<4 { hitEnemy(state, boss) }
        XCTAssertTrue(bossAlive(state))
        hitEnemy(state, boss)
        XCTAssertFalse(bossAlive(state))
        XCTAssertEqual(state.enemies.count, 0)
    }

    /// Победа не требует побеждать живую крысу.
    func test_победа_не_требует_побеждать_живую_крысу() {
        let state = waveFifteen()
        let boss = spawnBoss(state)
        for item in state.items { _ = applyItem(state, item.id) }
        XCTAssertEqual(state.phase, .won)
        XCTAssertTrue(bossAlive(state))
        XCTAssertTrue(bossState(state) === boss)
        XCTAssertEqual(checkOutcome(state), .won)
    }

    /// Пока крыса жива, волна не закончена.
    func test_пока_крыса_жива_волна_не_закончена() {
        let state = waveFifteen()
        state.wave.spawned = state.wave.total
        state.wave.eaten = state.wave.total
        _ = spawnBoss(state)
        advance(state, 1.0 / 60.0)
        XCTAssertEqual(state.phase, .fight)
    }

    /// Поражение: здоровье кота упало до нуля.
    func test_поражение_здоровье_кота_упало_до_нуля() {
        let state = createGameState(seed: 1)
        damageCat(state, 200)
        XCTAssertEqual(checkOutcome(state), .lost)
        XCTAssertEqual(state.phase, .lost)
    }

    /// После поражения партия больше не живёт.
    func test_после_поражения_партия_больше_не_живёт() {
        let state = createGameState(seed: 1)
        damageCat(state, 200)
        advance(state, 1.0 / 60.0)
        let time = state.time
        advance(state, 1)
        XCTAssertEqual(state.time, time)
    }

    /// Игра продолжается, пока кот жив.
    func test_игра_продолжается_пока_кот_жив() {
        let state = createGameState(seed: 1)
        XCTAssertEqual(checkOutcome(state), .playing)
        XCTAssertNotEqual(state.phase, .lost)
    }

    /// Враг, убитый у кота, считается зачищенным.
    func test_враг_убитый_у_кота_считается_зачищенным() {
        let state = createGameState(seed: 1)
        let enemy = spawnEnemy(state, .mouse, 100, 100)
        hitEnemy(state, enemy)
        XCTAssertEqual(state.enemies.count, 0)
        XCTAssertEqual(state.wave.eaten, 1)
    }
}
