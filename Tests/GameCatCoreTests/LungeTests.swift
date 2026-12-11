/**
 Бросок кота и очередь целей. Раздел дизайна 6.1, 6.2.

 Порт `tests/core/lunge.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class LungeTests: XCTestCase {
    /// Цель принимается в очередь.
    func test_цель_принимается_в_очередь() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .mouse, 0, 480)
        XCTAssertTrue(requestTarget(state, enemy.id))
        XCTAssertEqual(state.cat.targetQueue, [enemy.id])
    }

    /// Очередь держит до трёх целей.
    func test_очередь_держит_до_трёх_целей() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        let ids = (0..<4).map { i in spawnEnemy(state, .mouse, Double(i) * 10, 100).id }
        XCTAssertTrue(requestTarget(state, ids[0]))
        XCTAssertTrue(requestTarget(state, ids[1]))
        XCTAssertTrue(requestTarget(state, ids[2]))
        XCTAssertFalse(requestTarget(state, ids[3]))
        XCTAssertEqual(state.cat.targetQueue.count, CAT.queueSize)
    }

    /// Несуществующая цель не принимается.
    func test_несуществующая_цель_не_принимается() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        XCTAssertFalse(requestTarget(state, 999))
        XCTAssertEqual(state.cat.targetQueue.count, 0)
    }

    /// Одну и ту же цель дважды не ставят.
    func test_одну_и_ту_же_цель_дважды_не_ставят() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .mouse, 0, 480)
        XCTAssertTrue(requestTarget(state, enemy.id))
        XCTAssertFalse(requestTarget(state, enemy.id))
    }

    /// Кот бежит к цели со скоростью броска.
    func test_кот_бежит_к_цели_со_скоростью_броска() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .mouse, 0, 480)
        _ = requestTarget(state, enemy.id)
        advance(state, 1.0 / 60.0)
        XCTAssertTrue(isLunging(state))
        let pos = catPosition(state)
        // Кот двинулся влево, к врагу.
        XCTAssertLessThan(pos.x, SCREEN.catX)
    }

    /// Кот кусает врага и возвращается в центр.
    func test_кот_кусает_врага_и_возвращается_в_центр() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        _ = spawnEnemy(state, .mouse, 200, 480)
        let enemyId = state.enemies[0].id
        _ = requestTarget(state, enemyId)
        advance(state, 2)
        // Враг съеден: попадание и укус заняли CAT.biteTime.
        XCTAssertEqual(state.enemies.count, 0)
        XCTAssertEqual(state.wave.eaten, 1)
        XCTAssertEqual(state.wave.killed, 1)
        advance(state, 3)
        XCTAssertEqual(catPosition(state).x, SCREEN.catX, accuracy: 0.5)
        XCTAssertEqual(catPosition(state).y, SCREEN.catY, accuracy: 0.5)
    }

    /// Бросок длится не дольше `CAT.lungeMaxTime`.
    func test_бросок_длится_не_дольше_lungeMaxTime() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        // Крыса быстро ползёт прочь, но бросок всё равно ограничен по времени.
        let rat = spawnEnemy(state, .rat, 0, 480)
        _ = requestTarget(state, rat.id)
        advance(state, CAT.lungeMaxTime + 0.1)
        // Кот не обязан успеть: важно, что бросок не длится вечно.
        XCTAssertLessThanOrEqual(state.cat.lungeTimer, CAT.lungeMaxTime + 0.2)
    }

    /// Кот возвращается, если цель исчезла.
    func test_кот_возвращается_если_цель_исчезла() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .mouse, 0, 480)
        _ = requestTarget(state, enemy.id)
        advance(state, 0.2)
        state.enemies = []
        advance(state, 5)
        XCTAssertEqual(catPosition(state).x, SCREEN.catX, accuracy: 0.5)
        XCTAssertFalse(isLunging(state))
    }

    /// Врагу с пятью попаданиями нужно пять укусов.
    func test_врагу_с_пятью_попаданиями_нужно_пять_укусов() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        let rat = spawnEnemy(state, .rat, SCREEN.catX, SCREEN.catY)
        XCTAssertEqual(rat.hp, ENEMIES.rat.hits)
        for _ in 0..<4 {
            let before = state.enemies.count
            _ = requestTarget(state, rat.id)
            advance(state, 2)
            XCTAssertEqual(state.enemies.count, before)
        }
        _ = requestTarget(state, rat.id)
        advance(state, 2)
        XCTAssertEqual(state.enemies.count, 0)
    }
}
