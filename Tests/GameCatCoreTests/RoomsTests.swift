/**
 Поиск вещей в комнате: находки, прогресс комнат, переходы и подсказка.

 Порт `tests/core/rooms.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class RoomsTests: XCTestCase {
    /// Есть ли мебель в точке комнаты.
    private func onFurniture(_ room: RoomId, _ x: Double, _ y: Double) -> Bool {
        FURNITURE.rects(room).contains { rect in
            x >= rect.x && x <= rect.x + rect.w && y >= rect.y && y <= rect.y + rect.h
        }
    }

    /// Даёт 15 целей на каждой сложности.
    func test_даёт_15_целей_на_каждой_сложности() {
        for difficulty in DifficultyId.allCases {
            let state = createGameState(seed: 1, difficulty: difficulty)
            startWave(state, 1)
            XCTAssertEqual(state.items.count, 15)
        }
    }

    /// Пятнадцатая находка завершает комнату даже с живым врагом.
    func test_пятнадцатая_находка_завершает_комнату_даже_с_живым_врагом() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        updateWaves(state, 2)
        let enemy = spawnEnemy(state, .mouse, 250, 300)
        let ids = state.items.map(\.id)
        XCTAssertEqual(ids.count, 15)
        for id in ids { XCTAssertNotNil(applyItem(state, id)) }
        XCTAssertEqual(state.stats.itemsUsed, 15)
        XCTAssertEqual(state.phase, .upgrade)
        XCTAssertTrue(state.enemies.contains { $0 === enemy })
    }

    /// Время партии останавливается в неигровых фазах.
    func test_время_партии_останавливается_в_неигровых_фазах() {
        for phase in [Phase.menu, .upgrade, .won, .lost] {
            let state = createGameState(seed: 2)
            state.phase = phase
            let hunger = state.cat.hunger
            step(state, 1)
            XCTAssertEqual(state.time, 0)
            XCTAssertEqual(state.cat.hunger, hunger)
        }
    }

    /// Пустое поле при неполном сборе не заканчивает комнату.
    func test_пустое_поле_при_неполном_сборе_не_заканчивает_комнату() {
        let state = createGameState(seed: 11)
        startWave(state, 1)
        updateWaves(state, 2)
        state.wave.spawned = state.wave.total
        state.wave.eaten = state.wave.total
        updateWaves(state, 0)
        XCTAssertEqual(state.phase, .fight)
    }

    /// Три комнаты дают победу с 45 находками независимо от врагов.
    func test_три_комнаты_дают_победу_с_45_находками_независимо_от_врагов() {
        let state = createGameState(seed: 7)
        let rooms: [(RoomId, Int)] = [(.kitchen, 0), (.pantry, 15), (.attic, 30)]
        for (room, previous) in rooms {
            startRoom(state, room)
            let progress = roomProgress(state)
            XCTAssertEqual(progress.room, room)
            XCTAssertEqual(progress.found, 0)
            XCTAssertEqual(progress.foundInRun, previous)
            updateWaves(state, 2)
            _ = spawnEnemy(state, room == .attic ? .rat : .mouse, 250, 300)
            for item in state.items { XCTAssertNotNil(applyItem(state, item.id)) }
        }
        let progress = roomProgress(state)
        XCTAssertEqual(progress.found, 15)
        XCTAssertEqual(progress.foundInRun, 45)
        XCTAssertEqual(progress.totalInRun, 45)
        XCTAssertEqual(state.phase, .won)
    }

    /// Награды в комнате распределены по правилам.
    func test_награды_в_комнате_распределены_по_правилам() {
        for room in RoomId.allCases {
            let state = createGameState(seed: 42)
            startRoom(state, room)
            let defs = state.items.compactMap { FINDS.def($0.kind) }
            XCTAssertEqual(defs.count, 15)
            XCTAssertEqual(defs.filter { $0.buff != nil }.count, 3)
            XCTAssertEqual(defs.filter { $0.hunger > 0 }.count, 3)
            XCTAssertEqual(defs.filter { $0.health > 0 }.count, 1)
            XCTAssertEqual(defs.filter { $0.buff == nil && $0.hunger <= 0 && $0.health <= 0 }.count, 8)
            // Все пятнадцать вещей комнаты разные: и по виду, и по названию.
            XCTAssertEqual(Set(defs.map(\.kind)).count, 15)
            XCTAssertEqual(Set(defs.map(\.name)).count, 15)
        }
    }

    /// Подсвечивает оставшуюся вещь через 12 секунд и сбрасывает при подборе.
    func test_подсвечивает_оставшуюся_вещь_через_12_секунд() throws {
        let state = createGameState(seed: 42)
        startWave(state, 1)
        updateWaves(state, 2)
        for item in state.items.prefix(12) { _ = applyItem(state, item.id) }
        state.cat.health = 10000
        advance(state, 12.1)
        let hintId = try XCTUnwrap(state.hintItemId)
        XCTAssertTrue(state.items.contains { $0.id == hintId })
        _ = applyItem(state, hintId)
        XCTAssertNil(state.hintItemId)
    }

    /// Очки за врагов ограничены 150 за комнату.
    func test_очки_за_врагов_ограничены_150_за_комнату() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        updateWaves(state, 2)
        for _ in 0..<30 {
            let enemy = spawnEnemy(state, .goldMouse, 250, 300)
            killEnemy(state, enemy)
        }
        XCTAssertEqual(state.stats.enemyScore, 150)
    }

    /// Места комнаты доступны и не перекрывают HUD.
    func test_места_комнаты_доступны_и_не_перекрывают_hud() {
        for room in Campaign.legacyRooms {
            let state = createGameState(seed: 1)
            startRoom(state, room)
            for (i, item) in state.items.enumerated() {
                XCTAssertGreaterThanOrEqual(item.y, 338)
                XCTAssertGreaterThanOrEqual(item.x, 30)
                XCTAssertLessThanOrEqual(item.x, 510)
                XCTAssertLessThanOrEqual(item.y, 930)
                XCTAssertTrue(onFurniture(room, item.x, item.y))
                for other in state.items.dropFirst(i + 1) {
                    XCTAssertGreaterThan(jsHypot(item.x - other.x, item.y - other.y), 60)
                }
            }
        }
    }

    /// Гибель после 14 находок сохраняет прогресс партии.
    func test_гибель_после_14_находок_сохраняет_прогресс_партии() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        updateWaves(state, 2)
        for item in state.items.prefix(14) { _ = applyItem(state, item.id) }
        state.cat.health = 0
        step(state, 1.0 / 60.0)
        XCTAssertEqual(state.phase, .lost)
        let progress = roomProgress(state)
        XCTAssertEqual(progress.found, 14)
        XCTAssertEqual(progress.foundInRun, 14)
        XCTAssertEqual(progress.totalInRun, 45)
    }

    /// Появление соблюдает лимит, и изменение сложности не переставляет находки.
    func test_появление_соблюдает_лимит_и_смена_сложности_не_переставляет_находки() {
        let state = createGameState(seed: 3, difficulty: .normal)
        startWave(state, 1)
        updateWaves(state, 2)
        let items = state.items.map(\.id)
        for _ in 0..<20 { updateWaves(state, 3) }
        XCTAssertEqual(state.enemies.count, 3)
        setDifficulty(state, .hard)
        updateWaves(state, 3)
        XCTAssertEqual(state.enemies.count, 4)
        setDifficulty(state, .easy)
        updateWaves(state, 3)
        XCTAssertEqual(state.enemies.count, 4)
        XCTAssertEqual(state.items.map(\.id), items)
    }

    /// Последняя находка с баффом переносит эффект в следующую комнату.
    func test_последняя_находка_с_баффом_переносит_эффект_в_следующую_комнату() throws {
        let state = createGameState(seed: 2)
        startWave(state, 1)
        updateWaves(state, 2)
        let last = try XCTUnwrap(state.items.first { $0.kind == "kitchen-mint" })
        for item in state.items where item.id != last.id { _ = applyItem(state, item.id) }
        _ = applyItem(state, last.id)
        XCTAssertTrue(state.cat.buffs.contains { $0.kind == .haste })
        state.cat.targetQueue = [123]
        state.cat.currentTarget = 123
        XCTAssertTrue(chooseRoomUpgrade(state, state.roomOffer[0]))
        XCTAssertTrue(state.cat.buffs.contains { $0.kind == .haste })
        XCTAssertEqual(state.cat.targetQueue, [])
        XCTAssertNil(state.cat.currentTarget)
        XCTAssertEqual(state.wave.room, .pantry)
    }

    /// Повторное удаление врага не начисляет очки второй раз.
    func test_повторное_удаление_врага_не_начисляет_очки_второй_раз() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        let enemy = spawnEnemy(state, .mouse, 250, 300)
        killEnemy(state, enemy)
        let score = state.stats.enemyScore
        killEnemy(state, enemy)
        XCTAssertEqual(state.stats.enemyScore, score)
        XCTAssertEqual(state.stats.kills, 1)
    }

    /// Переход разрешён только после выбора предложенного улучшения и только один раз.
    func test_переход_разрешён_только_после_выбора_предложенного_улучшения() {
        let state = createGameState(seed: 4)
        startWave(state, 1)
        updateWaves(state, 2)
        for item in state.items { _ = applyItem(state, item.id) }
        let before = state.wave.room
        XCTAssertFalse(chooseRoomUpgrade(state, "not-offered"))
        XCTAssertEqual(state.wave.room, before)
        let choice = state.roomOffer[0]
        XCTAssertTrue(chooseRoomUpgrade(state, choice))
        XCTAssertEqual(state.wave.room, .pantry)
        XCTAssertFalse(chooseRoomUpgrade(state, choice))
        XCTAssertEqual(state.wave.room, .pantry)
    }

    /// Крыса появляется сразу после десятой находки на чердаке и только один раз.
    func test_крыса_появляется_сразу_после_десятой_находки_на_чердаке() {
        let state = createGameState(seed: 13)
        startRoom(state, .attic)
        updateWaves(state, 2)
        for item in state.items.prefix(9) { _ = applyItem(state, item.id) }
        XCTAssertFalse(state.enemies.contains { $0.kind == .rat })
        _ = applyItem(state, state.items[0].id)
        XCTAssertEqual(state.enemies.filter { $0.kind == .rat }.count, 1)
        _ = applyItem(state, state.items[0].id)
        updateWaves(state, 3)
        XCTAssertEqual(state.enemies.filter { $0.kind == .rat }.count, 1)
    }

    /// Состав кухни включает ядовитых и врагов с баффами во время поиска.
    func test_состав_кухни_включает_ядовитых_и_врагов_с_баффами() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        XCTAssertTrue(
            state.wave.composition.contains { $0 == .poisonMouse || $0 == .poisonCockroach }
        )
        XCTAssertTrue(
            state.wave.composition.contains {
                $0 == .boostMouse || $0 == .goldMouse || $0 == .fullCockroach
            }
        )
    }

    /// Бафф опыта удваивает опыт за находку.
    func test_бафф_опыта_удваивает_опыт_за_находку() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        updateWaves(state, 2)
        state.cat.buffs.append(BuffState(kind: .doubleXp, strength: 2, until: state.time + 10))
        _ = applyItem(state, state.items[0].id)
        XCTAssertEqual(state.cat.xp, 120)
    }

    /// Подсказка не продвигается при выборе улучшения.
    func test_подсказка_не_продвигается_при_выборе_улучшения() {
        let state = createGameState(seed: 1)
        startWave(state, 1)
        state.phase = .upgrade
        let previous = state.time
        for _ in 0..<100 { step(state, 1) }
        XCTAssertEqual(state.time, previous)
        XCTAssertNil(state.hintItemId)
    }
}
