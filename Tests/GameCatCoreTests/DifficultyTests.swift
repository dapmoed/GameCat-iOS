/**
 Сложности партии: множители чисел. Бэклог B3, B4.

 Порт `tests/core/difficulty.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class DifficultyTests: XCTestCase {
    /// Три сложности, каждая со своим идентификатором.
    func test_три_сложности_каждая_со_своим_идентификатором() {
        XCTAssertEqual(DIFFICULTIES.all.count, 3)
        XCTAssertEqual(Set(DIFFICULTIES.all.map(\.id)).count, 3)
        XCTAssertEqual(DIFFICULTIES.order, [.easy, .normal, .hard])
    }

    /// Обычная сложность не меняет нынешние числа.
    func test_обычная_сложность_не_меняет_нынешние_числа() {
        let normal = difficultyOf(.normal)
        XCTAssertEqual(normal.enemyCount, 1)
        XCTAssertEqual(normal.enemySpeed, 1)
        XCTAssertEqual(normal.catHealth, 1)
        XCTAssertEqual(normal.catHunger, 1)
        XCTAssertEqual(normal.biteDamage, 1)
    }

    /// Сложности переключаются по кругу.
    func test_сложности_переключаются_по_кругу() {
        XCTAssertEqual(DIFFICULTIES.next(.easy), .normal)
        XCTAssertEqual(DIFFICULTIES.next(.normal), .hard)
        XCTAssertEqual(DIFFICULTIES.next(.hard), .easy)
    }

    // Проверка не перенесена: в оригинале сложность — строка, и неизвестное
    // значение ('impossible') даёт обычную сложность. В порте сложность —
    // закрытое перечисление `DifficultyId`, неизвестное значение невозможно,
    // поэтому и падать не на что.

    /// Лёгкая: врагов меньше, кот крепче, кусают слабее.
    func test_лёгкая_врагов_меньше_кот_крепче_кусают_слабее() {
        XCTAssertLessThan(difficultyEnemyCount(.easy, 5), WAVES.enemyCount(5))
        XCTAssertLessThan(difficultySpeedMultiplier(.easy, 5), WAVES.speedMultiplier(5))
        XCTAssertEqual(difficultyCatHealth(.easy, 100), 130)
        XCTAssertEqual(difficultyCatHunger(.easy, 100), 120)
        XCTAssertEqual(difficultyBiteDamage(.easy, 10), 7, accuracy: 1e-6)
    }

    /// Сложная: врагов больше, кот слабее, кусают сильнее.
    func test_сложная_врагов_больше_кот_слабее_кусают_сильнее() {
        XCTAssertGreaterThan(difficultyEnemyCount(.hard, 5), WAVES.enemyCount(5))
        XCTAssertGreaterThan(difficultySpeedMultiplier(.hard, 5), WAVES.speedMultiplier(5))
        XCTAssertEqual(difficultyCatHealth(.hard, 100), 80)
        XCTAssertEqual(difficultyCatHunger(.hard, 100), 100)
        XCTAssertEqual(difficultyBiteDamage(.hard, 10), 13, accuracy: 1e-6)
    }

    /// Число врагов в волне остаётся целым.
    func test_число_врагов_в_волне_остаётся_целым() {
        for id in DIFFICULTIES.order {
            for wave in 1...WAVES.total {
                // Целочисленность в порте гарантирует тип `Int`.
                XCTAssertGreaterThan(difficultyEnemyCount(id, wave), 0)
            }
        }
    }

    /// Сложность хранится в партии и по умолчанию обычная.
    func test_сложность_хранится_в_партии_и_по_умолчанию_обычная() {
        XCTAssertEqual(createGameState(seed: 1).difficulty, .normal)
        XCTAssertEqual(createGameState(seed: 1, difficulty: .hard).difficulty, .hard)
    }

    /// Здоровье и сытость кота считаются по сложности.
    func test_здоровье_и_сытость_кота_считаются_по_сложности() {
        let easy = createGameState(seed: 1, difficulty: .easy)
        XCTAssertEqual(easy.cat.maxHealth, 130)
        XCTAssertEqual(easy.cat.health, 130)
        XCTAssertEqual(easy.cat.maxHunger, 120)
        XCTAssertEqual(easy.cat.hunger, 120)

        let hard = createGameState(seed: 1, difficulty: .hard)
        XCTAssertEqual(hard.cat.maxHealth, 80)
        XCTAssertEqual(hard.cat.health, 80)
    }

    /// Число врагов в волне зависит от сложности.
    func test_число_врагов_в_волне_зависит_от_сложности() {
        let easy = createGameState(seed: 1, difficulty: .easy)
        let normal = createGameState(seed: 1, difficulty: .normal)
        let hard = createGameState(seed: 1, difficulty: .hard)

        XCTAssertLessThan(waveEnemyCountFor(easy, 5), waveEnemyCountFor(normal, 5))
        XCTAssertGreaterThan(waveEnemyCountFor(hard, 5), waveEnemyCountFor(normal, 5))
    }

    /// Состав волны и её счётчик согласованы со сложностью.
    func test_состав_волны_и_её_счётчик_согласованы_со_сложностью() {
        let easy = createGameState(seed: 1, difficulty: .easy)
        startWave(easy, 5)
        XCTAssertEqual(easy.wave.total, waveEnemyCountFor(easy, 5))
        XCTAssertEqual(easy.wave.composition.count, easy.wave.total)
    }

    /// Количество находок не зависит от сложности и «Чутья».
    func test_количество_находок_не_зависит_от_сложности_и_чутья() {
        for difficulty in DIFFICULTIES.order {
            let state = createGameState(seed: 1, difficulty: difficulty)
            state.upgrades["sense"] = 5
            startWave(state, 1)
            XCTAssertEqual(state.items.count, 15)
            XCTAssertEqual(hintInterval(state), 6)
        }
    }

    /// Сложность партии меняется сразу.
    func test_сложность_партии_меняется_сразу() {
        let state = createGameState(seed: 1, difficulty: .normal)
        setDifficulty(state, .hard)
        XCTAssertEqual(state.difficulty, .hard)
    }

    /// Запас кота пересчитывается под новую сложность.
    func test_запас_кота_пересчитывается_под_новую_сложность() {
        let state = createGameState(seed: 1, difficulty: .normal)
        setDifficulty(state, .easy)
        XCTAssertEqual(state.cat.maxHealth, 130)
        XCTAssertEqual(state.cat.maxHunger, 120)

        setDifficulty(state, .hard)
        XCTAssertEqual(state.cat.maxHealth, 80)
        XCTAssertEqual(state.cat.maxHunger, 100)
    }

    /// Текущее здоровье идёт вместе с запасом и не выходит за него.
    func test_текущее_здоровье_идёт_вместе_с_запасом() {
        let state = createGameState(seed: 1, difficulty: .normal)
        state.cat.health = 50
        setDifficulty(state, .easy)
        // Половина запаса остаётся половиной: кот не получает и не теряет здоровье
        // из-за смены настройки.
        XCTAssertEqual(state.cat.health, 65)
        XCTAssertLessThanOrEqual(state.cat.health, state.cat.maxHealth)

        setDifficulty(state, .hard)
        XCTAssertEqual(state.cat.health, 40)
        XCTAssertGreaterThan(state.cat.health, 0)
    }

    /// Бонусы улучшений сохраняются.
    func test_бонусы_улучшений_сохраняются() {
        // «Крепкое здоровье» и «Большой желудок» уже взяты: их вклад в запас
        // переносится в новую сложность, а не теряется.
        let state = createGameState(seed: 1, difficulty: .normal)
        state.upgrades["health"] = 2
        state.upgrades["stomach"] = 1
        state.cat.maxHealth += 40
        state.cat.maxHunger += 20
        state.cat.health = 140
        state.cat.hunger = 120

        setDifficulty(state, .easy)
        XCTAssertEqual(state.cat.maxHealth, 170)
        XCTAssertEqual(state.cat.maxHunger, 140)
    }

    /// Число врагов и предметов меняется со следующей волны.
    func test_число_врагов_и_предметов_меняется_со_следующей_волны() {
        let state = createGameState(seed: 1, difficulty: .normal)
        startWave(state, 5)
        let before = waveEnemyCountFor(state, 5)

        setDifficulty(state, .hard)
        // Текущая волна уже собрана, а следующая считается по новой сложности.
        XCTAssertEqual(state.wave.total, before)
        XCTAssertGreaterThan(waveEnemyCountFor(state, 5), before)
        XCTAssertEqual(state.items.count, 15)
    }

    /// Та же сложность ничего не меняет.
    func test_та_же_сложность_ничего_не_меняет() {
        let state = createGameState(seed: 1, difficulty: .normal)
        state.cat.health = 42
        setDifficulty(state, .normal)
        XCTAssertEqual(state.cat.maxHealth, 100)
        XCTAssertEqual(state.cat.health, 42)
    }
}
