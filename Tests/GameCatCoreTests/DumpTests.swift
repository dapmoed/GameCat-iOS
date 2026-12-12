import Foundation
import XCTest
@testable import GameCatCore

/**
 Отладочный дамп состояния партии по шагам.

 Инструмент разбора расхождений с эталоном: Swift-дамп и TS-дамп (скрипт
 `node_modules/.cache/gamecat-dump/`) кладут состояние партии после каждого
 шага в JSON, после чего файлы сравниваются и находится первый расходящийся
 шаг.

 Запускается только при заданных переменных окружения:
 `DUMP_SEED`, `DUMP_DIFF`, `DUMP_STRATEGY`, `DUMP_STEPS`, `DUMP_OUT`.
 */
final class DumpTests: XCTestCase {
    private static let step = 1.0 / 60.0

    func testDumpState() throws {
        let env = ProcessInfo.processInfo.environment
        guard let seedText = env["DUMP_SEED"], let seed = UInt32(seedText) else {
            print("DumpTests: DUMP_SEED не задан — дамп пропущен")
            return
        }
        let difficulty = DifficultyId(rawValue: env["DUMP_DIFF"] ?? "easy") ?? .easy
        let strategy = BotStrategy(rawValue: env["DUMP_STRATEGY"] ?? "careful") ?? .careful
        let maxSteps = Int(env["DUMP_STEPS"] ?? "6000") ?? 6000
        let outPath = env["DUMP_OUT"] ?? "/tmp/sw_dump.json"

        let state = createGameState(seed: seed, difficulty: difficulty)
        startWave(state, 1)

        let rng = gameRng(state)
        let checkedDecor = Set<Int>()
        var nextThink: Double = 0
        var dump: [[String: Any]] = []

        for _ in 0..<maxSteps {
            if state.phase == .won || state.phase == .lost { break }

            if state.phase == .upgrade || state.time >= nextThink {
                nextThink = state.time + thinkInterval(strategy, rng)
                let actions = botActions(state, strategy, TARGET_LIMIT, checkedDecor)
                for action in actions {
                    let isTarget = if case .target = action { true } else { false }
                    let isItem = if case .item = action { true } else { false }
                    let isUpgrade = if case .upgrade = action { true } else { false }
                    let miss = strategy == .human
                        && (isTarget || isItem)
                        && !rng.chance(1 - 0.1)
                    if isUpgrade || !miss {
                        applyBotAction(state, action)
                    }
                }
            }

            advance(state, DumpTests.step)
            dump.append(snapshot(state))
        }

        let data = try JSONSerialization.data(withJSONObject: dump)
        try data.write(to: URL(fileURLWithPath: outPath))
        print("DumpTests: записано \(dump.count) шагов в \(outPath)")
    }

    // MARK: - Вспомогательное

    private func thinkInterval(_ strategy: BotStrategy, _ rng: BoundRng) -> Double {
        switch strategy {
        case .human: return rng.range(0.8, 1.3)
        case .careful: return 0.8
        case .passive: return 0.2
        }
    }

    private func applyBotAction(_ state: GameState, _ action: BotAction) {
        switch action {
        case let .target(enemyId):
            _ = requestTarget(state, enemyId)
        case let .item(itemId):
            guard let item = state.items.first(where: { $0.id == itemId }) else { return }
            if let hit = targetAt(state, item.x, item.y), hit == .item(id: item.id) {
                _ = applyItem(state, item.id)
            }
        case let .ability(kind, enemyId):
            switch kind {
            case .yell: _ = useYell(state)
            case .laser: _ = useLaser(state)
            case .ball: if let enemyId { _ = useBall(state, enemyId) }
            }
        case let .upgrade(id):
            _ = chooseRoomUpgrade(state, id)
        }
    }

    private func snapshot(_ state: GameState) -> [String: Any] {
        var result: [String: Any] = [:]
        result["time"] = state.time
        result["phase"] = state.phase.rawValue
        result["rng"] = Int(state.rng)
        result["roomFound"] = state.roomFound
        result["roomOffer"] = state.roomOffer
        result["roomUpgradeSelected"] = state.roomUpgradeSelected
        var itemsByRoom: [String: Any] = [:]
        for room in RoomId.allCases { itemsByRoom[room.rawValue] = state.itemsByRoom[room] ?? 0 }
        result["itemsByRoom"] = itemsByRoom
        result["roomEnemyScore"] = state.roomEnemyScore
        result["hintItemId"] = state.hintItemId as Any
        result["hintStartedAt"] = state.hintStartedAt
        result["lastFindOrHintAt"] = state.lastFindOrHintAt
        result["nextEnemyId"] = state.nextEnemyId
        result["nextItemId"] = state.nextItemId
        result["nextProjectileId"] = state.nextProjectileId
        result["upgrades"] = state.upgrades

        let cat = state.cat
        result["cat"] = [
            "x": cat.x, "y": cat.y, "age": cat.age.rawValue,
            "health": cat.health, "maxHealth": cat.maxHealth,
            "hunger": cat.hunger, "maxHunger": cat.maxHunger,
            "xp": cat.xp, "poisonUntil": cat.poisonUntil,
            "buffs": cat.buffs.map { ["kind": $0.kind.rawValue, "strength": $0.strength, "until": $0.until] },
            "targetQueue": cat.targetQueue,
            "currentTarget": cat.currentTarget as Any,
            "lungePhase": cat.lungePhase.rawValue,
            "lungeTimer": cat.lungeTimer, "biteTimer": cat.biteTimer,
            "yellCooldown": cat.yellCooldown, "laserCooldown": cat.laserCooldown,
            "ballCooldown": cat.ballCooldown,
            "laserTarget": cat.laserTarget.map { ["x": $0.x, "y": $0.y] } as Any,
        ]

        result["enemies"] = state.enemies.map { enemy in
            let entry: [String: Any] = [
                "id": enemy.id, "kind": enemy.kind.rawValue,
                "x": enemy.x, "y": enemy.y, "hp": enemy.hp,
                "biteTimer": enemy.biteTimer, "stealTimer": enemy.stealTimer,
                "dirX": enemy.dirX, "dirY": enemy.dirY,
                "zigzagPhase": enemy.zigzagPhase, "stunUntil": enemy.stunUntil,
                "appearedAt": enemy.appearedAt,
                "edge": enemy.edge.map { ["axis": $0.axis.rawValue, "line": $0.line, "side": $0.side, "from": $0.from, "to": $0.to] } as Any,
                "rail": enemy.rail.map { ["x": $0.x, "y": $0.y] } as Any,
            ]
            return entry
        }

        result["projectiles"] = state.projectiles.map { p in
            ["id": p.id, "x": p.x, "y": p.y, "dirX": p.dirX, "dirY": p.dirY, "targetId": p.targetId as Any] as [String: Any]
        }

        result["items"] = state.items.map { item in
            ["id": item.id, "kind": item.kind, "room": item.room.rawValue, "x": item.x, "y": item.y] as [String: Any]
        }

        let wave = state.wave
        result["wave"] = [
            "number": wave.number, "room": wave.room.rawValue,
            "spawned": wave.spawned, "eaten": wave.eaten, "killed": wave.killed,
            "total": wave.total, "bossSpawned": wave.bossSpawned,
            "nextSpawnIn": wave.nextSpawnIn, "introTimer": wave.introTimer,
            "composition": wave.composition.map(\.rawValue),
        ]

        let stats = state.stats
        result["stats"] = [
            "kills": stats.kills, "itemsUsed": stats.itemsUsed,
            "damageTaken": stats.damageTaken, "poisonEaten": stats.poisonEaten,
            "poisonEatenInWave": stats.poisonEatenInWave,
            "eatenNormal": stats.eatenNormal, "eatenGold": stats.eatenGold,
            "eatenPoison": stats.eatenPoison, "eatenBoss": stats.eatenBoss,
            "enemyScore": stats.enemyScore, "wavesCleared": stats.wavesCleared,
            "deathCause": stats.deathCause?.rawValue as Any,
        ]
        return result
    }
}
