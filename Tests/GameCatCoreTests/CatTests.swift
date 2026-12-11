/**
 Кот: здоровье, сытость, голодание. Раздел дизайна 6.2.

 Порт `tests/core/cat.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class CatTests: XCTestCase {
    /// Сытость падает на `CAT.hungerDrain` в секунду.
    func test_сытость_падает_на_hungerDrain_в_секунду() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        advance(state, 1)
        XCTAssertEqual(state.cat.hunger, CAT.maxHunger - CAT.hungerDrain, accuracy: 1e-5)
    }

    /// Сытость не падает ниже нуля.
    func test_сытость_не_падает_ниже_нуля() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        advance(state, 200)
        XCTAssertEqual(state.cat.hunger, 0)
    }

    /// При пустой сытости кот голодает.
    func test_при_пустой_сытости_кот_голодает() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        state.cat.hunger = 0
        let before = state.cat.health
        advance(state, 1)
        XCTAssertEqual(state.cat.health, before - CAT.starveDamage, accuracy: 1e-5)
    }

    /// Отравление ускоряет падение сытости вдвое.
    func test_отравление_ускоряет_падение_сытости_вдвое() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        state.cat.poisonUntil = 10
        advance(state, 1)
        XCTAssertEqual(
            state.cat.hunger,
            CAT.maxHunger - CAT.hungerDrain * CAT.poisonHungerMultiplier,
            accuracy: 1e-5
        )
    }

    /// После окончания отравления сытость падает как обычно.
    func test_после_окончания_отравления_сытость_падает_как_обычно() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        state.cat.poisonUntil = 0.5
        advance(state, 1)
        XCTAssertEqual(
            state.cat.hunger,
            CAT.maxHunger - CAT.hungerDrain * (0.5 * CAT.poisonHungerMultiplier + 0.5),
            accuracy: 1e-5
        )
    }

    /// Лечение не поднимает здоровье выше запаса.
    func test_лечение_не_поднимает_здоровье_выше_запаса() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        healCat(state, 100)
        XCTAssertEqual(state.cat.health, CAT.maxHealth)
    }

    /// Сытость не поднимается выше запаса.
    func test_сытость_не_поднимается_выше_запаса() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        feedCat(state, 100)
        XCTAssertEqual(state.cat.hunger, CAT.maxHunger)
    }

    /// Урон не опускает здоровье ниже нуля.
    func test_урон_не_опускает_здоровье_ниже_нуля() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        damageCat(state, 500)
        XCTAssertEqual(state.cat.health, 0)
        XCTAssertTrue(isDead(state))
    }

    /// Урон считается в статистике.
    func test_урон_считается_в_статистике() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        damageCat(state, 20)
        XCTAssertEqual(state.stats.damageTaken, 20)
    }

    /// Живой кот не считается мёртвым.
    func test_живой_кот_не_считается_мёртвым() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        XCTAssertFalse(isDead(state))
    }

    /// Шаг без голода не трогает здоровье.
    func test_шаг_без_голода_не_трогает_здоровье() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        let before = state.cat.health
        updateCat(state, 1.0 / 60.0)
        XCTAssertEqual(state.cat.health, before)
    }
}
