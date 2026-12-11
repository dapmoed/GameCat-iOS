/**
 Состояние партии и фиксированный шаг.

 Порт `tests/core/state.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class StateTests: XCTestCase {
    /// Партия начинается с котёнка в центре экрана.
    func test_начинается_с_котёнка_в_центре_экрана() {
        let state = createGameState(seed: 1)
        XCTAssertEqual(state.cat.x, SCREEN.catX)
        XCTAssertEqual(state.cat.y, SCREEN.catY)
        XCTAssertEqual(state.cat.age, .kitten)
        XCTAssertEqual(state.cat.health, CAT.maxHealth)
        XCTAssertEqual(state.cat.hunger, CAT.maxHunger)
        XCTAssertEqual(state.cat.xp, 0)
    }

    /// Партия начинается с первой волны в кухне и без врагов.
    func test_начинается_с_первой_волны_в_кухне_и_без_врагов() {
        let state = createGameState(seed: 1)
        XCTAssertEqual(state.wave.number, 1)
        XCTAssertEqual(state.wave.room, .kitchen)
        XCTAssertEqual(state.enemies.count, 0)
        XCTAssertEqual(state.items.count, 0)
        XCTAssertEqual(state.phase, .menu)
        XCTAssertEqual(state.time, 0)
    }

    /// Шаг увеличивает время ровно на 1/60 с.
    func test_шаг_увеличивает_время_ровно_на_одну_шестидесятую() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        step(state, STEP)
        XCTAssertEqual(state.time, STEP, accuracy: 1e-10)
        step(state, STEP)
        XCTAssertEqual(state.time, STEP * 2, accuracy: 1e-10)
    }

    /// `advance` даёт целое число шагов.
    func test_advance_даёт_целое_число_шагов() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        advance(state, 1)
        XCTAssertEqual(state.time, 60 * STEP, accuracy: 1e-10)
        XCTAssertEqual(state.time, 1, accuracy: 1e-10)
    }

    /// Дробный остаток шага отбрасывается.
    func test_дробный_остаток_шага_отбрасывается() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        advance(state, 0.5)
        XCTAssertEqual(state.time, 30 * STEP, accuracy: 1e-10)
        XCTAssertEqual(state.time, 0.5, accuracy: 1e-10)
    }

    /// Нулевое время не двигает партию.
    func test_нулевое_время_не_двигает_партию() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        advance(state, 0)
        XCTAssertEqual(state.time, 0)
    }
}
