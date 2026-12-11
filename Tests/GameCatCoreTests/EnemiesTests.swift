/**
 Враги: появление, движение, укусы и воровство. Раздел дизайна 6.3.

 Порт `tests/core/enemies.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class EnemiesTests: XCTestCase {
    /// Расстояние от врага до кота.
    private func distance(_ x: Double, _ y: Double) -> Double {
        jsHypot(x - SCREEN.catX, y - SCREEN.catY)
    }

    /// Враг ползёт к центру.
    func test_враг_ползёт_к_центру() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .mouse, 0, 480)
        let before = distance(enemy.x, enemy.y)
        advance(state, 1)
        XCTAssertEqual(distance(enemy.x, enemy.y), before - ENEMIES.mouse.speed, accuracy: 1e-3)
    }

    /// Скорость врага растёт с волной.
    func test_скорость_врага_растёт_с_волной() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        state.wave.number = 15
        let enemy = spawnEnemy(state, .mouse, 0, 480)
        let before = distance(enemy.x, enemy.y)
        advance(state, 1)
        let multiplier = 1 + 0.05 * 14
        XCTAssertEqual(
            before - distance(enemy.x, enemy.y),
            ENEMIES.mouse.speed * multiplier,
            accuracy: 1e-3
        )
    }

    /// Золотая мышь пробегает комнату насквозь.
    func test_золотая_мышь_пробегает_комнату_насквозь() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .goldMouse, 0, 480)
        advance(state, 4)
        // Мышь прошла мимо кота и продолжает идти прямо.
        XCTAssertGreaterThan(enemy.x, SCREEN.catX)
        XCTAssertEqual(enemy.y, 480, accuracy: 1e-3)
    }

    /// Золотая мышь уходит за край и волна её засчитывает.
    func test_золотая_мышь_уходит_за_край_и_волна_её_засчитывает() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        _ = spawnEnemy(state, .goldMouse, 0, 480)
        advance(state, 12)
        XCTAssertEqual(state.enemies.count, 0)
        XCTAssertEqual(state.wave.eaten, 1)
        // Ушедший враг не убит: счётчик убитых его не считает.
        XCTAssertEqual(state.wave.killed, 0)
    }

    /// Таракан ползёт зигзагом.
    func test_таракан_ползёт_зигзагом() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .cockroach, 0, 480)
        var offsets: [Double] = []
        for _ in 0..<200 {
            advance(state, 1.0 / 60.0)
            offsets.append(enemy.y - 480)
        }
        // Смещение вбок меняет знак — это зигзаг, а не прямая.
        XCTAssertGreaterThan(offsets.max() ?? 0, 1)
        XCTAssertLessThan(offsets.min() ?? 0, -1)
    }

    /// Враг кусает кота по расписанию.
    func test_враг_кусает_кота_по_расписанию() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        _ = spawnEnemy(state, .mouse, SCREEN.catX, SCREEN.catY)
        advance(state, 1)
        XCTAssertEqual(
            state.cat.health,
            CAT.maxHealth - (ENEMIES.mouse.bite?.damage ?? 0),
            accuracy: 1e-5
        )
    }

    /// После укуса враг ждёт перед следующим.
    func test_после_укуса_враг_ждёт_перед_следующим() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        _ = spawnEnemy(state, .mouse, SCREEN.catX, SCREEN.catY)
        advance(state, 1)
        let afterFirst = state.cat.health
        XCTAssertLessThan(afterFirst, CAT.maxHealth)
        advance(state, 0.5)
        XCTAssertEqual(state.cat.health, afterFirst)
    }

    /// Далёкий враг не кусает.
    func test_далёкий_враг_не_кусает() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        _ = spawnEnemy(state, .mouse, 0, 0)
        advance(state, 1)
        XCTAssertEqual(state.cat.health, CAT.maxHealth)
    }

    /// Ядовитый враг ворует сытость.
    func test_ядовитый_враг_ворует_сытость() throws {
        let steal = try XCTUnwrap(ENEMIES.poisonMouse.steal)
        let withEnemy = createGameState(seed: 1)
        withEnemy.phase = .fight
        let alone = createGameState(seed: 1)
        alone.phase = .fight
        _ = spawnEnemy(withEnemy, .poisonMouse, SCREEN.catX, SCREEN.catY)
        advance(withEnemy, 1.5)
        advance(alone, 1.5)
        XCTAssertEqual(alone.cat.hunger - withEnemy.cat.hunger, steal.hunger, accuracy: 1e-5)
    }

    /// Ядовитый враг не кусает.
    func test_ядовитый_враг_не_кусает() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        _ = spawnEnemy(state, .poisonMouse, SCREEN.catX, SCREEN.catY)
        advance(state, 3)
        XCTAssertEqual(state.cat.health, CAT.maxHealth)
    }

    /// Убитый враг уходит из партии и засчитывается волне.
    func test_убитый_враг_уходит_из_партии_и_засчитывается_волне() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        let enemy = spawnEnemy(state, .mouse, 100, 100)
        killEnemy(state, enemy)
        XCTAssertEqual(state.enemies.count, 0)
        XCTAssertEqual(state.wave.eaten, 1)
        XCTAssertEqual(state.stats.kills, 1)
    }

    /// Обновление врагов не трогает кота, если врагов нет.
    func test_обновление_врагов_не_трогает_кота_если_врагов_нет() {
        let state = createGameState(seed: 1)
        state.phase = .fight
        updateEnemies(state, 1.0 / 60.0)
        XCTAssertEqual(state.enemies.count, 0)
        XCTAssertEqual(state.cat.health, CAT.maxHealth)
    }
}
