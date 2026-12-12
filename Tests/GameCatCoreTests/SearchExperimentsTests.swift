import XCTest
@testable import GameCatCore

final class SearchExperimentsTests: XCTestCase {
    func testReplayingKitchenCoordinates() throws {
        let baseline = newRun(seed: 1, difficulty: .normal, room: .kitchen)
        var totals = [0,0]
        for seed in 2...201 {
            let state = newRun(seed: UInt32(seed), difficulty: .normal, room: .kitchen)
            let art = try XCTUnwrap(state.artwork)
            let variant = seed % 2 == 0 ? 1 : 0
            XCTAssertEqual(art.directory.lastPathComponent, variant == 1 ? "kitchenB" : "kitchen")
            state.phase = .fight
            for item in state.items {
                XCTAssertEqual(targetAt(state,item.x,item.y), .item(id: item.id))
                XCTAssertTrue((192..<960).contains(item.y) && (0..<540).contains(item.x))
                XCTAssertGreaterThan(jsHypot(item.x - 270, item.y - state.homeY), 50)
            }
            for item in baseline.items {
                if case .item(let id) = targetAt(state, item.x, item.y) { _ = applyItem(state,id) }
            }
            totals[variant] += state.roomFound
            XCTAssertLessThan(state.roomFound, 15)
            let restored = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(state))
            XCTAssertEqual(restored.artwork?.directory, art.directory)
            XCTAssertEqual(restored.searchGoals, state.searchGoals)
        }
        print("ROUTE successes out of 1500", totals)
        XCTAssertLessThan(totals[1], totals[0])
    }

    func testHintsFreezeAndRespectSense() {
        for level in 0...2 {
            let s = newRun(seed: 2, difficulty: .normal, room: .kitchen, permanentUpgrades: ["sense":level])
            updateWaves(s, 2)
            s.time = Double(12 - level * 3) - STEP
            updateRoomHint(s)
            XCTAssertNil(s.hintItemId)
            s.phase = .upgrade
            advance(s,30)
            XCTAssertNil(s.hintItemId)
            s.phase = .fight
            step(s,STEP)
            XCTAssertNotNil(s.hintItemId)
        }
    }

    func testOptionalBoss() {
        for clear in [true,false] {
            let s = newRun(seed: 7, difficulty: .normal, room: .attic)
            updateWaves(s,2)
            for item in s.items.prefix(10) { _ = applyItem(s,item.id) }
            guard let rat = bossState(s) else { return XCTFail("Нет крысы") }
            XCTAssertEqual(rat.hp,5)
            if clear { for _ in 0..<5 { hitEnemy(s,rat) } }
            for item in s.items { _ = applyItem(s,item.id) }
            XCTAssertEqual(s.phase,.won)
            XCTAssertEqual(bossAlive(s),!clear)
        }
    }
}

extension SearchExperimentsTests {
    /// Контролируемые изменения только в тестовом стенде, без подмены конфигурации игры.
    func testTempoExperiment() throws {
        guard ProcessInfo.processInfo.environment["GC_TEMPO"] == "1" else {
            throw XCTSkip("GC_TEMPO=1 включает серию из 3000 партий")
        }
        let rooms = Campaign.legacyRooms
        print("TEMPO mode,difficulty,interval,wins,losses,timeouts,firstSeconds,kitchenDamage,pantryDamage,atticDamage")
        for mode in ["exact","search","grace","limit"] {
            for difficulty in DIFFICULTIES.order where (mode == "exact" || mode == "search" || difficulty == .easy) {
                for delay in [30,60,120,240] where (mode == "exact" || mode == "search" || delay != 30) {
                    var wins = 0, losses = 0, first = [Double]()
                    var damage = [RoomId: Double]()
                    for seed in 1...100 {
                        let s = newRun(seed: UInt32(seed), difficulty: difficulty, room: .kitchen)
                        let rng = Rng(seed: UInt32(123_000 + seed))
                        var wait = delay
                        for tick in 1...18000 {
                            if s.phase == .won || s.phase == .lost { break }
                            if s.phase == .upgrade {
                                _ = chooseRoomUpgrade(s,s.roomOffer[0])
                                wait = delay
                            }
                            let before = s.stats.damageTaken
                            let room = s.wave.room
                            if s.phase == .fight && room == .kitchen {
                                if mode == "grace", s.roomFound == 0, s.time < WAVES.introTime + 8 {
                                    s.wave.nextSpawnIn = 2 * STEP
                                }
                                if mode == "limit", !s.enemies.isEmpty, s.wave.nextSpawnIn <= STEP {
                                    s.wave.nextSpawnIn = Campaign.rule(room).interval + 1.5
                                }
                            }
                            step(s,STEP)
                            damage[room,default: 0] += s.stats.damageTaken - before
                            guard s.phase == .fight else { continue }
                            if mode != "exact", tick % 72 == 0 {
                                if let target = s.enemies.first(where: { enemy in
                                    ENEMIES.def(enemy.kind).poison == nil &&
                                    targetAt(s,enemy.x,enemy.y) == .enemy(id: enemy.id)
                                }) {
                                    if !useBall(s,target.id) { _ = requestTarget(s,target.id) }
                                }
                            }
                            wait -= 1
                            guard wait == 0, let item = s.items.first else { continue }
                            wait = delay
                            if mode != "exact" {
                                if rng.chance(0.20) { wait += 90 }
                                if rng.chance(0.15) { continue }
                            }
                            if case .item(let id) = targetAt(s,item.x,item.y) {
                                _ = applyItem(s,id)
                                if s.stats.itemsUsed == 1 { first.append(s.time) }
                            }
                        }
                        if s.phase == .won { wins += 1 }
                        if s.phase == .lost { losses += 1 }
                    }
                    let seconds = first.reduce(0,+) / Double(max(1,first.count))
                    let metrics = ([seconds] + rooms.map { damage[$0,default: 0] / 100 })
                        .map { String(format: "%.2f", $0) }.joined(separator: ",")
                    print("TEMPO \(mode),\(difficulty.rawValue),\(Double(delay)/60),\(wins),\(losses),\(100-wins-losses),\(metrics)")
                }
            }
        }
    }
}
