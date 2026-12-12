import XCTest
@testable import GameCatCore

final class CombatTests: XCTestCase {
    func testContactTracksCat() {
        let s = createGameState(seed: 1)
        s.cat.x = 50
        let mouse = spawnEnemy(s, .mouse, 270, 480)
        mouse.biteTimer = 0
        updateEnemies(s, 0)
        XCTAssertEqual(s.cat.health, 100)
        mouse.x = 98.1
        XCTAssertTrue(enemiesAtCat(s).isEmpty)
        mouse.x = 97.9
        XCTAssertEqual(enemiesAtCat(s).first?.id, mouse.id)
        mouse.stunUntil = 1
        updateEnemies(s, 0)
        XCTAssertEqual(s.cat.health, 100)
        s.time = 1
        updateEnemies(s, 0)
        XCTAssertEqual(s.cat.health, 95)
    }

    func testFatalPoisonBeforeLevelUp() {
        for hp in [1.0, 20.0] {
            let s = createGameState(seed: 1)
            s.phase = .fight
            s.cat.health = hp
            s.cat.xp = 449
            s.cat.hunger = 0
            let e = spawnEnemy(s, .poisonMouse, 270, 480)
            s.cat.lungePhase = .bite
            s.cat.currentTarget = e.id
            step(s, STEP)
            XCTAssertEqual(s.phase, hp == 1 ? .lost : .fight)
            XCTAssertEqual(s.cat.age, hp == 1 ? .kitten : .teen)
            XCTAssertEqual(scoreBreakdown(s).penalty, hp == 1 ? -150 : 0)
        }
    }

    func testBiteDuringPoison() {
        let s = createGameState(seed: 1)
        s.cat.health = 1
        s.cat.poisonUntil = 9
        spawnEnemy(s, .mouse, 270, 480).biteTimer = 0
        updateEnemies(s, STEP)
        damageCat(s, 15)
        XCTAssertEqual(checkOutcome(s), .lost)
        XCTAssertEqual(deathCause(s), .bites)
        XCTAssertEqual(scoreBreakdown(s).penalty, 0)
    }

    func testRescaleAndTheft() {
        for hp in [0.0, 0.4, 100.0] {
            let s = createGameState(seed: 1)
            s.cat.health = hp
            for _ in 0..<30 {
                setDifficulty(s, .hard)
                setDifficulty(s, .easy)
                setDifficulty(s, .normal)
            }
            XCTAssertEqual(s.cat.health, hp, accuracy: 1e-8)
            s.cat.hunger = 1
            feedCat(s, -8)
            feedCat(s, 5)
            XCTAssertEqual(s.cat.hunger, 5)
        }
    }

    func testIntroAndBall() {
        let s = newRun(seed: 1, difficulty: .normal, room: .attic)
        XCTAssertFalse(useYell(s))
        XCTAssertEqual(s.cat.yellCooldown, 0)
        s.phase = .fight
        let e = spawnEnemy(s, .rat, 270, s.homeY - 220)
        XCTAssertFalse(useBall(s, e.id))
        e.y -= 0.1
        XCTAssertTrue(useBall(s, e.id))
        s.cat.ballCooldown = 0
        XCTAssertFalse(canUseAbility(s, .ball))
        s.projectiles = []
        e.y = s.homeY - 420
        XCTAssertTrue(useBall(s, e.id))
    }

    func testFrontAndFurniture() {
        let s = newRun(seed: 7, difficulty: .normal, room: .kitchen)
        s.phase = .fight
        let i = s.items.first { s.artwork?.occludes($0.x,$0.y) == true }!
        s.items = []
        _ = spawnEnemy(s, .mouse, i.x, i.y)
        XCTAssertNil(targetAt(s, i.x, i.y))
        _ = spawnEnemy(s, .mouse, 270, s.homeY)
        let top = spawnEnemy(s, .mouse, 270, s.homeY)
        XCTAssertEqual(targetAt(s, 270, s.homeY), .enemy(id: top.id))
    }
}

extension CombatTests {
    func testHitsKeepMethodAndTarget() {
        let s = createGameState(seed: 3)
        s.phase = .fight
        s.cat.xp = CAT.xpThresholds.senior
        updateAge(s)
        let mouse = spawnEnemy(s, .mouse, 270, 480)
        let rat = spawnEnemy(s, .rat, 120, 400)
        s.cat.currentTarget = mouse.id
        s.cat.lungePhase = .bite
        s.wave.nextSpawnIn = 20
        step(s, STEP)
        XCTAssertEqual(s.hits.map(\.method), [.bite, .laser])
        XCTAssertEqual(s.hits.map(\.id), [mouse.id, rat.id])
        XCTAssertEqual(s.hits.map(\.remaining), [0, 4])
        XCTAssertEqual(s.hits.last?.x, rat.x)
        step(s, STEP)
        XCTAssertTrue(s.hits.isEmpty)
    }

    func testVoiceAndStunRange() {
        let s = newRun(seed: 1, difficulty: .normal, room: .attic)
        s.phase = .fight
        let e = spawnEnemy(s, .mouse, 460, s.homeY)
        XCTAssertTrue(useYell(s))
        XCTAssertEqual(e.stunUntil, 0)
        s.cat.yellCooldown = 0
        applyUpgrade(s, "voice")
        XCTAssertTrue(useYell(s))
        XCTAssertEqual(e.stunUntil, 3)
    }

    func testQueueDropsVanishedTarget() {
        let s = createGameState(seed: 1)
        s.phase = .fight
        let e = spawnEnemy(s, .mouse, -100, 0)
        XCTAssertTrue(requestTarget(s, e.id))
        XCTAssertFalse(requestTarget(s, e.id))
        updateEnemies(s, STEP)
        XCTAssertTrue(s.cat.targetQueue.isEmpty)
        XCTAssertTrue(s.hits.isEmpty)
    }
}

extension CombatTests {
    func testBuffClockAndRenewal() {
        let s = newRun(seed: 2, difficulty: .normal, room: .kitchen)
        s.phase = .fight
        s.wave.nextSpawnIn = 60
        for kind in [BuffKind.full, .haste, .doubleXp] {
            addBuff(s, BuffState(kind: kind, strength: 2, until: 1))
        }
        XCTAssertEqual(activeBuffs(s).count, 3)
        addBuff(s, BuffState(kind: .full, strength: 2, until: 2))
        advance(s, 1.1)
        XCTAssertEqual(activeBuffs(s).map(\.kind), [.full])
        advance(s, 1.1)
        XCTAssertTrue(activeBuffs(s).isEmpty)
    }

    func testQueueLimitAndBallCooldown() {
        let s = newRun(seed: 2, difficulty: .normal, room: .pantry)
        s.phase = .fight
        for i in 0...3 {
            let enemy = spawnEnemy(s, .mouse, 270, s.homeY - 280)
            XCTAssertEqual(requestTarget(s, enemy.id), i < 3)
        }
        s.cat.ballCooldown = 0.1
        XCTAssertFalse(canThrow(s, at: s.enemies[0]))
        s.cat.ballCooldown = 0
        XCTAssertTrue(canThrow(s, at: s.enemies[0]))
    }
}

extension CombatTests {
    func testReturningCatReleasesOldTarget() {
        let s = createGameState(seed: 3)
        s.phase = .fight
        let e = spawnEnemy(s, .rat, 100, 300)
        s.cat.currentTarget = e.id
        s.cat.lungePhase = .return
        updateLunge(s, STEP)
        XCTAssertNil(s.cat.currentTarget)
        XCTAssertTrue(requestTarget(s, e.id))
    }
}
