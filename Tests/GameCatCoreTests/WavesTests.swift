/**
 Волны: расписание, конец волны, смена комнаты. Раздел дизайна 6.5.

 Порт `tests/core/waves.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class WavesTests: XCTestCase {
    /// Волны 1–5 — кухня, 6–10 — кладовая, 11–15 — чердак.
    func test_волны_идут_по_комнатам_кухня_кладовая_чердак() {
        for wave in 1...5 { XCTAssertEqual(waveRoom(wave), .kitchen) }
        for wave in 6...10 { XCTAssertEqual(waveRoom(wave), .pantry) }
        for wave in 11...15 { XCTAssertEqual(waveRoom(wave), .attic) }
    }

    /// Число врагов в волне — 6 + 3n.
    func test_число_врагов_в_волне_шесть_плюс_три_n() {
        XCTAssertEqual(waveEnemyCount(1), 9)
        XCTAssertEqual(waveEnemyCount(5), 21)
        XCTAssertEqual(waveEnemyCount(15), 51)
    }

    /// В кухне 70 % мышей, 20 % тараканов, 10 % яда.
    func test_в_кухне_70_процентов_мышей_20_процентов_тараканов_10_процентов_яда() {
        let state = createGameState(seed: 1)
        let kinds = waveComposition(state, 5)
        let total = Double(kinds.count)
        let mice = Double(kinds.filter { $0 == .mouse || $0 == .boostMouse || $0 == .goldMouse }.count)
        let roaches = Double(
            kinds.filter { $0 == .cockroach || $0 == .fullCockroach }.count
        )
        let poison = Double(
            kinds.filter { $0 == .poisonMouse || $0 == .poisonCockroach }.count
        )
        XCTAssertEqual(kinds.count, waveEnemyCount(5))
        XCTAssertEqual(mice / total, 0.7, accuracy: 0.05)
        XCTAssertEqual(roaches / total, 0.2, accuracy: 0.05)
        XCTAssertEqual(poison / total, 0.1, accuracy: 0.05)
    }

    /// В кладовой 45 / 30 / 25.
    func test_в_кладовой_45_30_25() {
        let state = createGameState(seed: 1)
        let kinds = waveComposition(state, 8)
        let total = Double(kinds.count)
        let mice = Double(kinds.filter { $0 == .mouse || $0 == .boostMouse || $0 == .goldMouse }.count)
        let roaches = Double(
            kinds.filter { $0 == .cockroach || $0 == .fullCockroach }.count
        )
        let poison = Double(
            kinds.filter { $0 == .poisonMouse || $0 == .poisonCockroach }.count
        )
        XCTAssertEqual(mice / total, 0.45, accuracy: 0.05)
        XCTAssertEqual(roaches / total, 0.3, accuracy: 0.05)
        XCTAssertEqual(poison / total, 0.25, accuracy: 0.05)
    }

    /// В комнатах доступны ядовитые враги и враги с баффами.
    func test_в_комнатах_доступны_ядовитые_враги_и_враги_с_баффами() {
        let state = createGameState(seed: 1)
        for wave in [1, 6, 11] {
            let kinds = waveComposition(state, wave)
            XCTAssertTrue(kinds.contains { $0 == .poisonMouse || $0 == .poisonCockroach })
            XCTAssertTrue(kinds.contains { $0 == .boostMouse || $0 == .goldMouse || $0 == .fullCockroach })
        }
    }

    /// Враги с баффами заменяют обычных, а не добавляются.
    func test_враги_с_баффами_заменяют_обычных() {
        let state = createGameState(seed: 1)
        let kinds = waveComposition(state, 6)
        XCTAssertEqual(kinds.count, waveEnemyCount(6))
    }

    /// Улучшение «Удача» повышает долю врагов с баффами.
    func test_улучшение_удача_повышает_долю_врагов_с_баффами() {
        let plain = createGameState(seed: 1)
        let lucky = createGameState(seed: 1)
        lucky.upgrades["luck"] = 4
        func count(_ state: GameState) -> Int {
            waveComposition(state, 6).filter {
                $0 == .boostMouse || $0 == .goldMouse || $0 == .fullCockroach
            }.count
        }
        XCTAssertGreaterThan(count(lucky), count(plain))
    }

    /// Волна начинается с объявления в 1,5 с.
    func test_волна_начинается_с_объявления_в_полторы_секунды() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        XCTAssertEqual(state.phase, .intro)
        XCTAssertEqual(state.wave.introTimer, WAVES.introTime, accuracy: 1e-5)
        advance(state, WAVES.introTime + 0.1)
        XCTAssertEqual(state.phase, .fight)
    }

    /// Враги появляются с нужным интервалом.
    func test_враги_появляются_с_нужным_интервалом() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        advance(state, WAVES.introTime + 0.1)
        XCTAssertEqual(state.enemies.count, 1)
        advance(state, 3)
        XCTAssertEqual(state.enemies.count, 2)
    }

    /// Враг появляется из-под мебели, а не с края экрана.
    func test_враг_появляется_из_под_мебели() throws {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        advance(state, WAVES.introTime + 0.1)
        let enemy = try XCTUnwrap(state.enemies.first)
        // У врага есть кромка мебели, из-под которой он выходит.
        let edge = try XCTUnwrap(enemy.edge)
        // Пока враг не выбрался, он за кромкой: с той стороны, где мебель.
        XCTAssertTrue(behindEdge(edge.axis == .x ? enemy.y : enemy.x, edge))
        // Края экрана враг не касается: он появляется внутри комнаты.
        let toEdge = min(enemy.x, enemy.y, SCREEN.width - enemy.x, SCREEN.height - enemy.y)
        XCTAssertGreaterThan(toEdge, 0)
    }

    /// Волна не закончена, пока враги не появились.
    func test_волна_не_закончена_пока_враги_не_появились() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        advance(state, WAVES.introTime + 0.1)
        XCTAssertFalse(waveFinished(state))
    }

    /// Последняя находка сразу завершает чердак.
    func test_последняя_находка_сразу_завершает_чердак() {
        let state = createGameState(seed: 1)
        startWave(state, 11)
        state.phase = .fight
        for item in state.items { _ = applyItem(state, item.id) }
        XCTAssertEqual(state.phase, .won)
    }

    /// Сбор 15 находок предлагает улучшение.
    func test_сбор_15_находок_предлагает_улучшение() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        state.phase = .fight
        for item in state.items { _ = applyItem(state, item.id) }
        XCTAssertEqual(state.phase, .upgrade)
    }
}
