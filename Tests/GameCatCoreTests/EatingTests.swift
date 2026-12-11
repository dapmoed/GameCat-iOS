/**
 Съедание врага: сытость, опыт, яд и баффы. Раздел дизайна 6.3.

 Порт `tests/core/eating.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class EatingTests: XCTestCase {
    /// Обычный враг даёт сытость и опыт.
    func test_обычный_враг_даёт_сытость_и_опыт() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        state.cat.hunger = 50
        let enemy = spawnEnemy(state, .mouse, 100, 100)
        eatEnemy(state, enemy)
        XCTAssertEqual(state.cat.hunger, 50 + ENEMIES.mouse.eat.hunger)
        XCTAssertEqual(state.cat.xp, ENEMIES.mouse.eat.xp)
    }

    /// Сытость не превышает запас.
    func test_сытость_не_превышает_запас() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .mouse, 100, 100)
        eatEnemy(state, enemy)
        XCTAssertEqual(state.cat.hunger, CAT.maxHunger)
    }

    /// Ядовитый враг отравляет и не даёт сытости.
    func test_ядовитый_враг_отравляет_и_не_даёт_сытости() throws {
        let poison = try XCTUnwrap(ENEMIES.poisonMouse.poison)
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .poisonMouse, 100, 100)
        let before = state.cat.health
        eatEnemy(state, enemy)
        XCTAssertEqual(state.cat.health, before - poison.damage)
        XCTAssertEqual(state.cat.hunger, CAT.maxHunger)
        XCTAssertGreaterThan(state.cat.poisonUntil, state.time)
    }

    /// Отравление не копится, а обновляет срок.
    func test_отравление_не_копится_а_обновляет_срок() throws {
        let poison = try XCTUnwrap(ENEMIES.poisonMouse.poison)
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .poisonMouse, 100, 100)
        eatEnemy(state, enemy)
        let first = state.cat.poisonUntil
        advance(state, 2)
        eatEnemy(state, enemy)
        XCTAssertGreaterThan(state.cat.poisonUntil, first)
        XCTAssertEqual(state.cat.poisonUntil, state.time + poison.duration, accuracy: 1e-5)
    }

    /// Враг с баффом выдаёт бафф нужной силы и срока.
    func test_враг_с_баффом_выдаёт_бафф_нужной_силы_и_срока() throws {
        let buff = try XCTUnwrap(ENEMIES.boostMouse.buff)
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .boostMouse, 100, 100)
        eatEnemy(state, enemy)
        XCTAssertTrue(hasBuff(state, .haste))
        XCTAssertEqual(state.cat.buffs[0].strength, buff.strength)
        XCTAssertEqual(state.cat.buffs[0].until, state.time + buff.duration, accuracy: 1e-5)
    }

    /// Бафф «Опыт ×2» удваивает опыт, полученный после него.
    func test_бафф_опыт_удваивает_опыт_полученный_после_него() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .goldMouse, 100, 100)
        eatEnemy(state, enemy)
        // Собственный опыт золотой мыши не удваивается: удваивается то, что
        // кот съест за следующие десять секунд.
        XCTAssertEqual(state.cat.xp, ENEMIES.goldMouse.eat.xp)
        XCTAssertEqual(xpGain(state, 10), 20)
    }

    /// Бафф «Сытость» останавливает падение сытости.
    func test_бафф_сытость_останавливает_падение_сытости() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .fullCockroach, 100, 100)
        eatEnemy(state, enemy)
        let before = state.cat.hunger
        advance(state, 3)
        XCTAssertEqual(state.cat.hunger, before)
    }

    /// После срока баффа сытость снова падает.
    func test_после_срока_баффа_сытость_снова_падает() throws {
        let buff = try XCTUnwrap(ENEMIES.fullCockroach.buff)
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .fullCockroach, 100, 100)
        eatEnemy(state, enemy)
        advance(state, buff.duration + 1)
        let before = state.cat.hunger
        advance(state, 1)
        XCTAssertLessThan(state.cat.hunger, before)
        XCTAssertFalse(hasBuff(state, .full))
    }

    /// Яд и бафф не мешают друг другу.
    func test_яд_и_бафф_не_мешают_друг_другу() throws {
        let poison = try XCTUnwrap(ENEMIES.poisonCockroach.poison)
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .poisonCockroach, 100, 100)
        eatEnemy(state, enemy)
        XCTAssertEqual(state.cat.health, CAT.maxHealth - poison.damage)
        XCTAssertEqual(state.cat.xp, ENEMIES.poisonCockroach.eat.xp)
    }
}
