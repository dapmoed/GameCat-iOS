import XCTest
@testable import GameCatCore

final class ProgressionTests: XCTestCase {
    func testPermanentLevels() {
        for room in RoomId.allCases {
            for difficulty in DIFFICULTIES.order {
                for level in 0...3 {
                    let result = runGame(seed: 7, maxSeconds: 0, difficulty: difficulty, room: room,
                                         permanentUpgrades: ["health": level, "stomach": level])
                    XCTAssertEqual(result.health, difficultyCatHealth(difficulty, CAT.maxHealth) + Double(20 * level))
                    XCTAssertEqual(result.hunger, difficultyCatHunger(difficulty, CAT.maxHunger) + Double(20 * level))
                }
            }
        }
    }

    func testSenseStopsAtTwo() {
        let state = createGameState(seed: 1)
        for seconds in [12.0, 9, 6] {
            XCTAssertEqual(hintInterval(state), seconds)
            applyUpgrade(state, "sense")
        }
        XCTAssertEqual(state.upgrades["sense"], 2)
        XCTAssertFalse(availableUpgrades(state).contains { $0.id == "sense" })
    }

    func testRouteSurvivesTransitionsAndOldSave() throws {
        for (start, total) in [(RoomId.kitchen, 45), (.pantry, 30), (.attic, 15)] {
            let state = createGameState(seed: 12)
            startRoomWithAge(state, start)
            repeat {
                advance(state, 2)
                for item in state.items { _ = applyItem(state, item.id) }
                XCTAssertEqual(roomProgress(state).totalInRun, total)
                if state.phase == .upgrade { XCTAssertTrue(chooseRoomUpgrade(state, state.roomOffer[0])) }
            } while state.phase == .intro
            XCTAssertEqual(state.stats.itemsUsed, total)
            let data = try JSONEncoder().encode(state)
            var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            object.removeValue(forKey: "routeStart")
            let restored = try JSONDecoder().decode(GameState.self, from: JSONSerialization.data(withJSONObject: object))
            XCTAssertEqual(roomProgress(restored).totalInRun, total)
        }
    }

    func testMedalsAndRecords() {
        for found in [0, 14] {
            for mode in [DifficultyId.easy, .hard] {
                let s = newRun(seed: 1, difficulty: mode, room: .kitchen)
                advance(s, 2)
                for item in s.items.prefix(found) { _ = applyItem(s, item.id) }
                setDifficulty(s, mode == .easy ? .hard : .easy)
                XCTAssertEqual(s.roomMedals, 1)
                XCTAssertEqual(s.recordKey, "kitchen.mixed")
                for item in s.items { _ = applyItem(s, item.id) }
                XCTAssertTrue(chooseRoomUpgrade(s, s.roomOffer[0]))
                XCTAssertEqual(s.roomMedals, mode == .easy ? 3 : 1)
                XCTAssertEqual(s.recordKey, "kitchen.mixed")
            }
        }
        let keys = RoomId.allCases.flatMap { room in
            DIFFICULTIES.order.map { newRun(seed: 7, difficulty: $0, room: room).recordKey }
        }
        XCTAssertEqual(Set(keys).count, 18)
    }

    func testEarlyDefeat() {
        for (start, total) in [(RoomId.kitchen, 45), (.pantry, 30), (.attic, 15)] {
            let state = newRun(seed: 12, difficulty: .normal, room: start)
            advance(state, 2)
            for item in state.items.prefix(7) { _ = applyItem(state, item.id) }
            state.cat.health = 0
            step(state, STEP)
            XCTAssertEqual(state.phase, .lost)
            XCTAssertEqual(roomProgress(state).foundInRun, 7)
            XCTAssertEqual(roomProgress(state).totalInRun, total)
        }
    }
}
