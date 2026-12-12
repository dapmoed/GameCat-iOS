import XCTest
@testable import GameCatCore

/**
 Сериализация состояния партии.

 Состояние сериализуется в JSON — для диагностики (снимок партии, сравнение
 с веб-версией) и для тестов. Проверяем, что состояние после партии
 кодируется и декодируется без потерь.
 */
final class SerializationTests: XCTestCase {
    /// Состояние партии после нескольких шагов: в нём есть всё, что нужно
    /// проверить, — враги, находки, баффы, снаряды и волна.
    private func playedState() -> GameState {
        let state = createGameState(seed: 7, difficulty: .normal)
        startWave(state, 1)
        for _ in 0..<600 { advance(state, STEP) }
        return state
    }

    func testСостояниеПартииКодируетсяВJSON() throws {
        let state = playedState()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(state)

        let json = try XCTUnwrap(
            try JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        // В дампе должны быть ключи, по которым состояние сравнивают с вебом.
        for key in ["seed", "difficulty", "time", "phase", "cat", "enemies", "items", "wave", "stats"] {
            XCTAssertNotNil(json[key], "в дампе нет ключа \(key)")
        }
    }

    func testСостояниеПослеДекодированияСовпадает() throws {
        let state = playedState()
        let data = try JSONEncoder().encode(state)
        let restored = try JSONDecoder().decode(GameState.self, from: data)

        XCTAssertEqual(restored.seed, state.seed)
        XCTAssertEqual(restored.difficulty, state.difficulty)
        XCTAssertEqual(restored.time, state.time)
        XCTAssertEqual(restored.phase, state.phase)
        XCTAssertEqual(restored.rng, state.rng)
        XCTAssertEqual(restored.cat.x, state.cat.x)
        XCTAssertEqual(restored.cat.y, state.cat.y)
        XCTAssertEqual(restored.cat.age, state.cat.age)
        XCTAssertEqual(restored.cat.health, state.cat.health)
        XCTAssertEqual(restored.cat.hunger, state.cat.hunger)
        XCTAssertEqual(restored.cat.xp, state.cat.xp)
        XCTAssertEqual(restored.cat.targetQueue, state.cat.targetQueue)
        XCTAssertEqual(restored.cat.currentTarget, state.cat.currentTarget)
        XCTAssertEqual(restored.cat.lungePhase, state.cat.lungePhase)
        XCTAssertEqual(restored.cat.buffs.count, state.cat.buffs.count)
        XCTAssertEqual(restored.enemies.count, state.enemies.count)
        XCTAssertEqual(restored.items.count, state.items.count)
        XCTAssertEqual(restored.wave.number, state.wave.number)
        XCTAssertEqual(restored.wave.room, state.wave.room)
        XCTAssertEqual(restored.wave.spawned, state.wave.spawned)
        XCTAssertEqual(restored.wave.eaten, state.wave.eaten)
        XCTAssertEqual(restored.stats.kills, state.stats.kills)
        XCTAssertEqual(restored.stats.itemsUsed, state.stats.itemsUsed)
        XCTAssertEqual(restored.upgrades, state.upgrades)
    }

    /// Декодированное состояние должно продолжать партию так же: правила не
    /// должны отличаться от состояния, которое не сериализовали.
    func testДекодированноеСостояниеИграетТакЖе() {
        let state = playedState()
        let data = try? JSONEncoder().encode(state)
        let restored = try? JSONDecoder().decode(GameState.self, from: data ?? Data())

        guard let restored else {
            XCTFail("состояние не декодировалось")
            return
        }

        let original = playedState()
        advance(original, 5)
        advance(restored, 5)

        XCTAssertEqual(original.time, restored.time)
        XCTAssertEqual(original.cat.health, restored.cat.health)
        XCTAssertEqual(original.cat.hunger, restored.cat.hunger)
        XCTAssertEqual(original.enemies.count, restored.enemies.count)
        XCTAssertEqual(original.stats.kills, restored.stats.kills)
        XCTAssertEqual(original.stats.itemsUsed, restored.stats.itemsUsed)
    }
}
