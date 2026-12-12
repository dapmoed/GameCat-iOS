import XCTest
@testable import GameCatCore

/// Независимая выборка. В обычной сборке запускается короткая проверка,
/// GC_PACE=1 включает полный отчёт для сравнения версий.
final class SearchPaceTests: XCTestCase {
    func testPaceByStart() {
        let full = ProcessInfo.processInfo.environment["GC_PACE"] == "1"
        let samples = full ? 400 : 3
        for room in RoomId.allCases {
            var wins = 0, losses = 0
            var times = [Double]()
            for i in 1...samples {
                let seed = UInt32(25_000_000 + i * 1009)
                let s = newRun(seed: seed, difficulty: .normal, room: room)
                s.wave.bossSpawned = true
                while s.time < 60 && s.stats.damageTaken == 0 && s.cat.hunger >= s.cat.maxHunger - s.time * CAT.hungerDrain - 0.1 {
                    step(s, STEP)
                }
                times.append(s.time)
                let run = runGame(seed: seed, maxSeconds: 300, strategy: .human, difficulty: .normal, room: room)
                if run.outcome == RunOutcome.won { wins += 1 }
                if run.outcome == RunOutcome.lost { losses += 1 }
            }
            times.sort()
            print("PACE", room, samples, wins, losses, times[0], times[samples / 2], times.last!)
            XCTAssertGreaterThan(times[0], WAVES.introTime)
        }
    }
}
