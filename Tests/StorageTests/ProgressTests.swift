import XCTest
import GameCatCore
@testable import GameCatStorage

final class ProgressTests: XCTestCase {
    let suite = "GameCatTests." + UUID().uuidString
    var db: UserDefaults { UserDefaults(suiteName: suite)! }
    override func tearDown() { db.removePersistentDomain(forName: suite) }

    func testEmptyAndComplete() throws {
        XCTAssertEqual(Store.loadProfile(db), .empty)
        var profile = Profile.empty
        profile.medals = 100
        for room in RoomId.allCases { profile.unlock(room) }
        for id in Profile.permanentUpgradeIDs { while profile.buy(id) {} }
        XCTAssertEqual(profile.level(of: "sense"), 2)
        XCTAssertEqual(profile.medals, 46)
        XCTAssertFalse(profile.buy("unknown"))
        XCTAssertTrue(Store.saveProfile(profile, db))
        XCTAssertEqual(Store.loadProfile(db), profile)
    }

    func testLegacyRefundAndRecord() throws {
        let old = Data(#"{"medals":4,"openedRooms":["kitchen","pantry"],"permanentUpgrades":{"sense":3,"health":3}}"#.utf8)
        db.set(old, forKey: Store.profileKey)
        db.set(1234, forKey: Store.recordKey)
        for _ in 0..<3 {
            let profile = Store.loadProfile(db)
            XCTAssertEqual(profile.medals, 10)
            XCTAssertEqual(profile.level(of: "sense"), 2)
            XCTAssertEqual(profile.level(of: "health"), 3)
            XCTAssertEqual(profile.legacyRecord, 1234)
            XCTAssertTrue(profile.isOpened(.pantry))
            XCTAssertTrue(Store.saveProfile(profile, db))
        }
        XCTAssertEqual(db.data(forKey: Store.profileKey), old)
    }

    func testCorruptionAndFutureVersion() throws {
        for bytes in ["{", #"{"version":99,"profile":{}}"#] {
            let data = Data(bytes.utf8)
            db.set(data, forKey: Store.progressKey)
            XCTAssertEqual(Store.loadProfile(db), .empty)
            XCTAssertFalse(Store.saveProfile(.empty, db))
            XCTAssertEqual(db.data(forKey: Store.progressKey), data)
        }
    }

    func testBackupAndUnknownVersionWithBackup() {
        var p = Profile.empty
        p.medals = 9
        XCTAssertTrue(Store.saveProfile(p, db))
        p.medals = 10
        XCTAssertTrue(Store.saveProfile(p, db))
        db.set(Data("{".utf8), forKey: Store.progressKey)
        XCTAssertEqual(Store.loadProfile(db).medals, 9)
        db.set(Data(#"{"version":23}"#.utf8), forKey: Store.progressKey)
        XCTAssertFalse(Store.saveProfile(p, db))
    }

    func testOldBrokenDataIsPreserved() {
        let data = Data("broken".utf8)
        db.set(data, forKey: Store.profileKey)
        XCTAssertEqual(Store.loadProfile(db), .empty)
        XCTAssertFalse(Store.saveProfile(.empty, db))
        XCTAssertEqual(db.data(forKey: Store.profileKey), data)
    }

    func testInterruptedMigrationAndIndependentRecords() throws {
        db.set(Data(#"{"medals":4,"openedRooms":["kitchen"],"permanentUpgrades":{"sense":3}}"#.utf8),
               forKey: Store.profileKey)
        var profile = Store.loadProfile(db)
        XCTAssertEqual(profile.medals, 10)
        // Прерывание после записи копии, до переключения активного ключа.
        db.removeObject(forKey: Store.progressKey)
        profile = Store.loadProfile(db)
        XCTAssertEqual(profile.medals, 10)
        profile.records = ["kitchen.easy": 2345, "attic.mixed": 600]
        XCTAssertTrue(Store.saveProfile(profile, db))
        XCTAssertEqual(Store.loadProfile(db), profile)
        XCTAssertEqual(Store.loadProfile(db).level(of: "sense"), 2)
    }

    func testInsufficientMedalsAndFinalLevel() {
        var p = Profile.empty
        p.addMedals(1)
        XCTAssertFalse(p.buy("sense"))
        XCTAssertEqual(p.medals, 1)
        p.addMedals(11)
        XCTAssertTrue(p.buy("sense"))
        XCTAssertTrue(p.buy("sense"))
        XCTAssertFalse(p.buy("sense"))
        XCTAssertEqual(p.medals, 6)
    }
}

extension ProgressTests {
    func testAtomicRoomAndCheckpoint() throws {
        let s = newRun(seed: 29, difficulty: .easy, room: .kitchen)
        advance(s, 2)
        for i in s.items { _ = applyItem(s, i.id) }
        let id = UUID()
        var p = Profile.empty
        let rewards = [RoomReward(room: .kitchen, medals: 1, unlocked: .pantry)]
        p.medals = 1
        p.unlock(.pantry)
        p.checkpoint = try Checkpoint.pack(id: id, state: s, rewards: rewards, newRecord: false)
        XCTAssertTrue(Store.saveProfile(p, db))
        let loaded = Store.loadProfile(db)
        let game = try Checkpoint.read(XCTUnwrap(loaded.checkpoint))
        XCTAssertEqual(game.id, id)
        XCTAssertEqual(game.state.roomOffer, s.roomOffer)
        XCTAssertEqual(game.rewards, rewards)
        XCTAssertEqual(loaded.medals, 1)
        XCTAssertThrowsError(try Checkpoint.read(Data("bad".utf8)))
    }
}

extension ProgressTests {
    func testAnnexOpensOnlyAfterCompletion() throws {
        var p = Profile.empty
        p.unlock(.pantry)
        p.unlock(.attic)
        p.medals = 11
        p.permanentUpgrades = ["paws": 2]
        p.records = ["kitchen.easy": 1234]
        XCTAssertTrue(Store.saveProfile(p, db))
        XCTAssertEqual(Store.loadProfile(db), p)
        XCTAssertFalse(Store.loadProfile(db).isOpened(.library))
        let s = newRun(seed: 1, difficulty: .normal, room: .attic)
        advance(s, 2)
        for item in s.items { _ = applyItem(s, item.id) }
        p.checkpoint = try Checkpoint.pack(id: UUID(), state: s,
            rewards: [RoomReward(room: .attic, medals: 2, unlocked: nil)], newRecord: false)
        db.set(try JSONEncoder().encode(p), forKey: Store.profileKey)
        let old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(p))
        let data = try JSONSerialization.data(withJSONObject: ["version": 1, "profile": old])
        db.set(data, forKey: Store.progressKey)
        let migrated = Store.loadProfile(db)
        XCTAssertTrue(migrated.isOpened(.library))
        XCTAssertEqual(migrated.medals, 11)
        XCTAssertEqual(migrated.permanentUpgrades, p.permanentUpgrades)
        XCTAssertEqual(migrated.records, p.records)
        XCTAssertTrue(Store.saveProfile(migrated, db))
        XCTAssertEqual(Store.loadProfile(db), migrated)
    }
}

extension ProgressTests {
    func testMixedVersionCheckpointFinishesLegacyRoom() throws {
        for room in [RoomId.pantry, .attic] {
            let state = newRun(seed: 1, difficulty: .normal, room: room, sceneVersion: 0)
            advance(state, 2)
            for item in state.items.prefix(3) { _ = applyItem(state, item.id) }
            let bytes = try Checkpoint.pack(id: UUID(), state: state, rewards: [], newRecord: false)
            var root = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
            var old = try XCTUnwrap(root["state"] as? [String: Any])
            old["sceneVersion"] = 1
            root["state"] = old
            let restored = try Checkpoint.read(JSONSerialization.data(withJSONObject: root)).state
            XCTAssertNil(restored.artwork?.directory)
            XCTAssertEqual(restored.roomFound, 3)
            for target in restored.items {
                let found = try XCTUnwrap(tapItem(restored, target.x, target.y))
                XCTAssertEqual(found.id, target.id)
                XCTAssertNotNil(applyItem(restored, found.id))
            }
            if room == .pantry {
                XCTAssertTrue(chooseRoomUpgrade(restored, restored.roomOffer[0]))
                XCTAssertEqual(restored.artwork?.room, .attic)
            } else {
                XCTAssertEqual(restored.phase, .won)
            }
        }
    }
}
