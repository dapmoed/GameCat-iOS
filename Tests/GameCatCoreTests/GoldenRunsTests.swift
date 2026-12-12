import XCTest
@testable import GameCatCore

/**
 Сверка порта с эталоном веб-версии.

 Эталон снят скриптом `scripts/golden-export.mjs` из веб-репозитория
 (см. `docs/golden-format.md`). Тест играет те же партии тем же ботом и
 сверяет все поля итога.
 */
final class GoldenRunsTests: XCTestCase {
    /// Запись партии в эталоне.
    private struct GoldenRun: Decodable {
        let seed: UInt32
        let difficulty: String
        let strategy: String
        let maxSeconds: Double
        let outcome: String
        let wave: Int
        let age: String
        let health: Double
        let hunger: Double
        let kills: Int
        let itemsUsed: Int
        let itemsByRoom: [String: Int]
        let upgrades: [String: Int]
        let ageWaves: [String: Double]
        let cause: String
        let seconds: Double
        let score: Double
    }

    /// Файл эталона.
    private struct GoldenFile: Decodable {
        let version: Int
        let source: String
        let maxSeconds: Double
        let seeds: [UInt32]
        let difficulties: [String]
        let strategies: [String]
        let runs: [GoldenRun]
    }

    /// Путь к эталону: от файла теста вверх до корня репозитория.
    private var goldenURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures/golden/runs.json")
    }

    private func loadGolden() throws -> GoldenFile {
        let data = try Data(contentsOf: goldenURL)
        return try JSONDecoder().decode(GoldenFile.self, from: data)
    }

    func testGoldenRunsMatchWebCore() throws {
        let golden = try loadGolden()
        XCTAssertEqual(golden.version, 1)
        XCTAssertFalse(golden.runs.isEmpty, "Эталон пуст: перегенерируй runs.json")

        let url = goldenURL.deletingLastPathComponent().appendingPathComponent("ios-contact-v1.json")
        let approved = try JSONDecoder().decode([String: [String: [String]]].self, from: Data(contentsOf: url))
        var differences: [String: [String: [String]]] = [:]
        var failures: [String] = []

        for expected in golden.runs {
            guard let difficulty = DifficultyId(rawValue: expected.difficulty),
                  let strategy = BotStrategy(rawValue: expected.strategy)
            else {
                XCTFail("Неизвестная сложность или стратегия в эталоне: \(expected)")
                continue
            }

            let actual = runGame(
                seed: expected.seed,
                maxSeconds: expected.maxSeconds,
                strategy: strategy,
                difficulty: difficulty, sceneVersion: 0
            )

            let key = "\(expected.seed)/\(expected.difficulty)/\(expected.strategy)"
            func compare(_ name: String, _ expectedValue: String, _ actualValue: String) {
                guard expectedValue != actualValue else { return }
                let pair = [expectedValue, actualValue]
                differences[key, default: [:]][name] = pair
                if approved[key]?[name] != pair {
                    failures.append("\(key) \(name): эталон \(expectedValue), факт \(actualValue)")
                }
            }

            compare("outcome", expected.outcome, actual.outcome)
            compare("wave", "\(expected.wave)", "\(actual.wave)")
            compare("age", expected.age, actual.age.rawValue)
            compare("health", "\(expected.health)", "\(actual.health)")
            compare("hunger", "\(expected.hunger)", "\(actual.hunger)")
            compare("kills", "\(expected.kills)", "\(actual.kills)")
            compare("itemsUsed", "\(expected.itemsUsed)", "\(actual.itemsUsed)")
            compare("cause", expected.cause, actual.cause)
            compare("seconds", "\(expected.seconds)", "\(actual.seconds)")
            compare("score", "\(expected.score)", "\(actual.score)")

            // Счётчики по комнатам.
            for room in RoomId.allCases {
                let expectedCount = expected.itemsByRoom[room.rawValue] ?? 0
                let actualCount = actual.itemsByRoom[room] ?? 0
                compare("itemsByRoom.\(room.rawValue)", "\(expectedCount)", "\(actualCount)")
            }

            // Уровни улучшений.
            let expectedUpgrades = expected.upgrades
            let actualUpgrades = actual.upgrades
            for (id, level) in expectedUpgrades {
                compare("upgrades.\(id)", "\(level)", "\(actualUpgrades[id] ?? 0)")
            }
            for (id, level) in actualUpgrades where expectedUpgrades[id] == nil {
                compare("upgrades.\(id)", "0", "\(level)")
            }

            // Волны смены возраста.
            for age in [CatAge.teen, .adult, .senior] {
                let expectedWave = expected.ageWaves[age.rawValue]
                let actualWave = actual.ageWaves[age]
                compare("ageWaves.\(age.rawValue)", "\(expectedWave ?? 0)", "\(actualWave ?? 0)")
            }
        }

        // Если отличие исчезло, его тоже нужно разобрать и удалить из версии.
        for (key, fields) in approved {
            for field in fields.keys where differences[key]?[field] == nil {
                failures.append("Исчезло отличие \(key) \(field)")
            }
        }
        if !failures.isEmpty {
            let head = failures.prefix(40).joined(separator: "\n")
            XCTFail("Эталон разошёлся в \(failures.count) полях:\n\(head)")
        }
    }
}
