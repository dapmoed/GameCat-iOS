/**
 Очки партии: правила подсчёта. Бэклог B2.

 Порт `tests/core/score.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class ScoreTests: XCTestCase {
    /// За обычного врага дают очки по весу.
    func test_за_обычного_врага_дают_очки_по_весу() {
        let state = createGameState(seed: 1)
        let enemy = spawnEnemy(state, .mouse, 100, 100)
        eatEnemy(state, enemy)
        killEnemy(state, enemy)

        let score = scoreBreakdown(state)
        XCTAssertEqual(score.enemies, SCORE.enemy.normal)
    }

    /// Золотой, ядовитый и босс стоят по-разному.
    func test_золотой_ядовитый_и_босс_стоят_по_разному() {
        let state = createGameState(seed: 1)
        for kind in [EnemyKind.goldMouse, .poisonMouse, .rat] {
            let enemy = spawnEnemy(state, kind, 100, 100)
            eatEnemy(state, enemy)
            killEnemy(state, enemy)
        }

        let score = scoreBreakdown(state)
        XCTAssertEqual(
            score.enemies,
            min(150, SCORE.enemy.gold + SCORE.enemy.poison + SCORE.enemy.boss)
        )
    }

    /// За предмет дают очки.
    func test_за_предмет_дают_очки() {
        let state = createGameState(seed: 1)
        state.stats.itemsUsed = 3
        XCTAssertEqual(scoreBreakdown(state).items, 3 * SCORE.item)
    }

    /// За каждую пройденную волну дают очки.
    func test_за_каждую_пройденную_волну_дают_очки() {
        let state = createGameState(seed: 1)
        state.stats.wavesCleared = 4
        XCTAssertEqual(scoreBreakdown(state).waves, 4 * SCORE.wave)
    }

    /// Бонус зависит от оставшихся здоровья и сытости.
    func test_бонус_зависит_от_оставшихся_здоровья_и_сытости() {
        let state = createGameState(seed: 1)
        state.cat.health = 60
        state.cat.hunger = 40

        let score = scoreBreakdown(state)
        XCTAssertEqual(score.bonus, 60 * SCORE.health + 40 * SCORE.hunger)
    }

    /// Штраф за смерть от яда вычитается из итога.
    func test_штраф_за_смерть_от_яда_вычитается_из_итога() {
        let state = createGameState(seed: 1)
        state.stats.deathCause = .poison

        let score = scoreBreakdown(state)
        XCTAssertEqual(score.penalty, -SCORE.poisonPenalty)
        XCTAssertEqual(
            score.total,
            score.enemies + score.items + score.waves + score.bonus + score.penalty
        )
    }

    /// Смерть не от яда штрафа не даёт.
    func test_смерть_не_от_яда_штрафа_не_даёт() {
        let state = createGameState(seed: 1)
        state.stats.deathCause = .bites
        XCTAssertEqual(scoreBreakdown(state).penalty, 0)
    }

    /// Итог равен сумме составляющих.
    func test_итог_равен_сумме_составляющих() {
        let state = createGameState(seed: 1)
        state.stats.enemyScore = 90
        state.stats.itemsUsed = 2
        state.stats.wavesCleared = 3
        state.cat.health = 50
        state.cat.hunger = 20

        let score = scoreBreakdown(state)
        let sum = score.enemies + score.items + score.waves + score.bonus + score.penalty
        XCTAssertEqual(score.total, sum)
    }

    /// Один и тот же счёт считается одинаково.
    func test_один_и_тот_же_счёт_считается_одинаково() {
        let state = createGameState(seed: 42)
        state.stats.enemyScore = 70
        state.stats.wavesCleared = 2
        let first = scoreBreakdown(state)
        let second = scoreBreakdown(state)
        XCTAssertEqual(first.enemies, second.enemies)
        XCTAssertEqual(first.items, second.items)
        XCTAssertEqual(first.waves, second.waves)
        XCTAssertEqual(first.bonus, second.bonus)
        XCTAssertEqual(first.penalty, second.penalty)
        XCTAssertEqual(first.total, second.total)
    }

    /// Пустая партия даёт только бонус за здорового кота.
    func test_пустая_партия_даёт_только_бонус_за_здорового_кота() {
        // Кот в начале партии здоров и сыт: очки за это есть, а вот за врагов,
        // предметы и волны — нет.
        let score = scoreBreakdown(createGameState(seed: 1))
        XCTAssertEqual(score.enemies, 0)
        XCTAssertEqual(score.items, 0)
        XCTAssertEqual(score.waves, 0)
        XCTAssertEqual(score.total, score.bonus)
    }

    /// Счёт в бою считает набранное: враги, предметы, волны.
    func test_счёт_в_бою_считает_набранное() {
        let state = createGameState(seed: 1)
        let enemy = spawnEnemy(state, .mouse, 100, 100)
        eatEnemy(state, enemy)
        killEnemy(state, enemy)
        state.stats.itemsUsed = 2
        state.stats.wavesCleared = 1

        XCTAssertEqual(
            liveScore(state),
            SCORE.enemy.normal + 2 * SCORE.item + SCORE.wave
        )
    }

    /// Бонусы за здоровье и сытость в счёт боя не входят.
    func test_бонусы_за_здоровье_и_сытость_в_счёт_боя_не_входят() {
        // Бонус начисляется в конце партии: пока кот жив, счёт в бою от урона
        // не уменьшается.
        let state = createGameState(seed: 1)
        state.cat.health = 60
        state.cat.hunger = 40
        let before = liveScore(state)

        state.cat.health = 10
        state.cat.hunger = 5
        XCTAssertEqual(liveScore(state), before)
    }

    /// Штраф за яд ждёт конца партии.
    func test_штраф_за_яд_ждёт_конца_партии() {
        let state = createGameState(seed: 1)
        state.stats.deathCause = .poison
        XCTAssertEqual(liveScore(state), 0)
    }

    /// Живой счёт не больше итога партии.
    func test_живой_счёт_не_больше_итога_партии() {
        let state = createGameState(seed: 1)
        let enemy = spawnEnemy(state, .goldMouse, 100, 100)
        eatEnemy(state, enemy)
        killEnemy(state, enemy)
        state.stats.wavesCleared = 2
        let live = liveScore(state)
        let total = scoreBreakdown(state).total
        XCTAssertLessThanOrEqual(live, total)
    }

    /// Быстро убранный враг даёт полный вес.
    func test_быстро_убранный_враг_даёт_полный_вес() {
        XCTAssertEqual(speedFactor(0), 1)
        XCTAssertEqual(speedFactor(SCORE.speed.fast), 1)
    }

    /// Вес убывает линейно и доходит до нуля.
    func test_вес_убывает_линейно_и_доходит_до_нуля() {
        let fast = SCORE.speed.fast
        let slow = SCORE.speed.slow
        XCTAssertEqual(speedFactor(fast + (slow - fast) / 2), 0.5, accuracy: 1e-6)
        XCTAssertEqual(speedFactor(slow), 0)
        XCTAssertEqual(speedFactor(slow + 30), 0)
    }

    /// Чем дольше враг жил, тем меньше очков.
    func test_чем_дольше_враг_жил_тем_меньше_очков() {
        let state = createGameState(seed: 1)
        let enemy = spawnEnemy(state, .mouse, 100, 100)

        // Враг только что появился: полный вес.
        XCTAssertEqual(enemyScore(state, enemy), SCORE.enemy.normal)

        // Пять секунд прошло: вес упал.
        state.time += 5
        let later = enemyScore(state, enemy)
        XCTAssertLessThan(later, SCORE.enemy.normal)
        XCTAssertGreaterThan(later, 0)
    }

    /// Через двенадцать секунд враг не стоит ничего.
    func test_через_двенадцать_секунд_враг_не_стоит_ничего() {
        let state = createGameState(seed: 1)
        let enemy = spawnEnemy(state, .goldMouse, 100, 100)
        state.time += SCORE.speed.slow
        XCTAssertEqual(enemyScore(state, enemy), 0)
    }

    /// Убитый без съедения тоже приносит очки.
    func test_убитый_без_съедения_тоже_приносит_очки() {
        // Клубок и лазер убирают врага, не кормя кота: очки за скорость начисляются
        // и здесь.
        let state = createGameState(seed: 1)
        let enemy = spawnEnemy(state, .mouse, 100, 100)
        killEnemy(state, enemy)
        XCTAssertEqual(scoreBreakdown(state).enemies, SCORE.enemy.normal)
    }

    /// Сбежавший враг очков не даёт.
    func test_сбежавший_враг_очков_не_даёт() {
        let state = createGameState(seed: 1)
        let enemy = spawnEnemy(state, .mouse, 100, 100)
        // Враг ушёл за край экрана: волна продолжается, очков нет.
        enemy.x = -100
        updateEnemies(state, 0.016)
        XCTAssertEqual(scoreBreakdown(state).enemies, 0)
    }

    /// Один и тот же враг даёт одинаковые очки при одинаковом времени.
    func test_один_и_тот_же_враг_даёт_одинаковые_очки() {
        let state = createGameState(seed: 7)
        let enemy = spawnEnemy(state, .poisonMouse, 100, 100)
        state.time += 4
        XCTAssertEqual(enemyScore(state, enemy), enemyScore(state, enemy))
    }
}
