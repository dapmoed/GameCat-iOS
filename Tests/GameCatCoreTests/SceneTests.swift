import XCTest
@testable import GameCatCore

final class SceneTests: XCTestCase {
    func testKitchenArtwork() throws {
        let s = newRun(seed: 1, difficulty: .normal, room: .kitchen)
        s.phase = .fight
        let art = try XCTUnwrap(s.artwork)
        XCTAssertGreaterThanOrEqual(art.items.count + art.decor.count, 50)
        XCTAssertEqual(s.items.count, 15)
        XCTAssertFalse(art.occludes(270,s.homeY))
        XCTAssertNil(targetAt(s,270,s.homeY))
        for item in s.items {
            XCTAssertEqual(art.object(item.x,item.y)?.key, item.objectKey)
            XCTAssertEqual(targetAt(s,item.x,item.y), .item(id: item.id))
            XCTAssertNotNil(applyItem(s,item.id))
            XCTAssertNil(targetAt(s,item.x,item.y))
        }
        XCTAssertEqual(s.phase, .upgrade)
    }
}

extension SceneTests {
    func testHintWaitsThenRotatesWithoutDisclosingAllTargets() throws {
        for count in 1...15 {
            let state = newRun(seed: 9, difficulty: .normal, room: .kitchen)
            updateWaves(state, 2)
            for item in state.items.prefix(15 - count) { _ = applyItem(state, item.id) }
            XCTAssertNil(state.hintItemId)
            state.time = 11.99
            updateRoomHint(state)
            XCTAssertNil(state.hintItemId)
            state.time = 12
            updateRoomHint(state)
            let first = try XCTUnwrap(state.hintItemId)
            state.time = 14
            updateRoomHint(state)
            XCTAssertNil(state.hintItemId)
            state.time = 24
            updateRoomHint(state)
            let second = try XCTUnwrap(state.hintItemId)
            if count > 1 { XCTAssertNotEqual(first, second) }
            XCTAssertNotNil(applyItem(state, second))
            XCTAssertNil(state.hintItemId)
            XCTAssertNil(applyItem(state, second))
        }
    }

    func testVisibleMaskAndFurniture() throws {
        let s = newRun(seed: 1, difficulty: .normal, room: .kitchen)
        s.phase = .fight
        let art = try XCTUnwrap(s.artwork)
        let target = try XCTUnwrap(s.items.first { art.occludes($0.x, $0.y) })
        let mouse = spawnEnemy(s, .mouse, target.x, target.y)
        XCTAssertEqual(targetAt(s, target.x, target.y), .item(id: target.id))
        _ = applyItem(s, target.id)
        XCTAssertNil(targetAt(s, target.x, target.y))
        mouse.x = 275
        mouse.y = s.homeY
        XCTAssertFalse(art.occludes(mouse.x, mouse.y))
        XCTAssertEqual(targetAt(s, mouse.x, mouse.y), .enemy(id: mouse.id))
    }
}

extension SceneTests {
    func testEveryLayerAndTarget() throws {
        for room in RoomId.allCases {
            let state = newRun(seed: 1, difficulty: .normal, room: room)
            let art = try XCTUnwrap(state.artwork)
            state.phase = .fight
            XCTAssertEqual(Set(state.items.map(\.kind)), Set(FINDS.roomFinds[room] ?? []))
            for obj in art.items {
                XCTAssertGreaterThan(jsHypot(Double(obj.x)-270, Double(obj.y)-state.homeY), 50, obj.name)
            }
            let files = ["floor"] + (art.parts + art.decor).map(\.key)
                + art.items.flatMap { ["item-" + $0.key, "shadow-" + $0.key, "hint-" + $0.key] }
            for file in files {
                let url = art.directory.appendingPathComponent(file + ".png")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path), file)
            }
            for item in state.items {
                XCTAssertEqual(targetAt(state, item.x, item.y), .item(id: item.id))
                XCTAssertEqual(art.object(item.x, item.y)?.key, item.objectKey)
                XCTAssertGreaterThan(item.y, HUD.height)
                XCTAssertNotNil(applyItem(state,item.id))
            }
            XCTAssertEqual(state.phase, Campaign.next(room) == nil ? .won : .upgrade)
        }
    }
}

extension SceneTests {
    func testListOnDifferentSeeds() throws {
        var pools = [URL: Set<String>]()
        var previous: Set<String>?

        for seed in 1...100 {
            let s = newRun(seed: UInt32(seed), difficulty: .normal, room: .kitchen)
            s.phase = .fight
            let art = try XCTUnwrap(s.artwork)
            let goals = s.searchGoals
            let ids = Set(goals.map(\.key))
            XCTAssertEqual(ids.count, 15)
            XCTAssertEqual(Set(goals.map(\.name)).count, 15)
            XCTAssertNotEqual(previous, ids)
            previous = ids
            pools[art.directory, default: []].formUnion(ids)
            for obj in art.items {
                let item = tapItem(s,Double(obj.x),Double(obj.y))
                XCTAssertEqual(item != nil, ids.contains(obj.key))
                if let item { XCTAssertEqual(item.objectKey,obj.key) }
            }
            let target = try XCTUnwrap(s.items.first)
            let reward = try XCTUnwrap(applyItem(s, target.id))
            XCTAssertEqual(reward.name, goals[0].name)
            XCTAssertEqual(s.searchGoals.filter(\.found).count, 1)
            let copy = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(s))
            XCTAssertEqual(copy.searchGoals,s.searchGoals)
            XCTAssertEqual(copy.searchGoals.map(\.key),goals.map(\.key))
        }
        for alternate in [false,true] {
            let art = try XCTUnwrap(RoomArtwork.load(.kitchen, alternate: alternate))
            XCTAssertEqual(pools[art.directory]?.count,art.items.count)
        }
    }
}

extension SceneTests {
    func testEveryStartIsPlayable() throws {
        for start in RoomId.allCases {
            let route = Campaign.route(from: start)
            let s = newRun(seed: 123, difficulty: .normal, room: start)
            XCTAssertTrue([45, 30, 15].contains(roomProgress(s).totalInRun))
            for rule in route {
                XCTAssertEqual(s.wave.room, rule.id)
                let art = try XCTUnwrap(s.artwork)
                XCTAssertGreaterThanOrEqual(art.items.count + art.decor.count, 50)
                XCTAssertEqual(s.searchGoals.count, 15)
                XCTAssertEqual(Set(s.searchGoals.map(\.name)).count, 15)
                advance(s, 2)
                for target in s.items {
                    XCTAssertEqual(targetAt(s,target.x,target.y), .item(id: target.id))
                    XCTAssertNotNil(applyItem(s, target.id))
                }
                if s.phase == .upgrade { XCTAssertTrue(chooseRoomUpgrade(s, s.roomOffer[0])) }
            }
            XCTAssertEqual(s.phase, .won)
            XCTAssertEqual(s.stats.itemsUsed, 15 * route.count)
            XCTAssertEqual(s.stats.wavesCleared, route.count)
        }
    }
}
