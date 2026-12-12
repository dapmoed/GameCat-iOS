/**
 Находки: раскладка комнаты, подбор и награда.

 Порт `tests/core/items.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class ItemsTests: XCTestCase {
    /// Одинаковое зерно и комната дают одинаковые места и награды.
    func test_одинаковое_зерно_и_комната_дают_одинаковые_места_и_награды() {
        let first = createGameState(seed: 101)
        let second = createGameState(seed: 101)
        startWave(first, 1)
        startWave(second, 1)
        XCTAssertEqual(first.items.map(\.id), second.items.map(\.id))
        XCTAssertEqual(first.items.map(\.kind), second.items.map(\.kind))
        XCTAssertEqual(first.items.map(\.room), second.items.map(\.room))
        XCTAssertEqual(first.items.map(\.x), second.items.map(\.x))
        XCTAssertEqual(first.items.map(\.y), second.items.map(\.y))
    }

    /// В комнате пятнадцать разных вещей.
    func test_в_комнате_пятнадцать_разных_вещей() {
        let state = createGameState(seed: 7)
        startWave(state, 1)
        XCTAssertEqual(state.items.count, 15)
        XCTAssertEqual(Set(state.items.map(\.kind)).count, 15)
        XCTAssertEqual(Set(state.items.map { "\($0.x):\($0.y)" }).count, 15)
    }

    /// Еда действует, очки и опыт начисляются один раз.
    func test_еда_действует_очки_и_опыт_начисляются_один_раз() throws {
        let state = createGameState(seed: 2)
        startWave(state, 1)
        let item = try XCTUnwrap(state.items.first { $0.kind == "kitchen-fish" })
        XCTAssertNil(tapItem(state, item.x, item.y))
        updateWaves(state, 2)
        state.cat.hunger = 20
        XCTAssertEqual(applyItem(state, item.id)?.hunger, 35)
        XCTAssertEqual(state.cat.hunger, 55)
        XCTAssertNil(applyItem(state, item.id))
        XCTAssertEqual(state.stats.itemsUsed, 1)
        XCTAssertEqual(state.cat.xp, 60)
        XCTAssertEqual(scoreBreakdown(state).items, 50)
    }

    /// Бафф активируется при подборе и обычная вещь тоже засчитывается.
    func test_бафф_активируется_при_подборе_и_обычная_вещь_тоже_засчитывается() throws {
        let state = createGameState(seed: 4)
        startWave(state, 1)
        updateWaves(state, 2)
        let buff = try XCTUnwrap(state.items.first { $0.kind == "kitchen-mint" })
        let ordinary = try XCTUnwrap(
            state.items.first { $0.kind.hasPrefix("kitchen-") && $0.kind != "kitchen-mint" }
        )
        XCTAssertEqual(state.cat.buffs.count, 0)
        XCTAssertEqual(applyItem(state, buff.id)?.buff?.kind, .haste)
        XCTAssertEqual(state.cat.buffs[0].kind, .haste)
        XCTAssertEqual(state.cat.buffs[0].until, state.time + 8)
        XCTAssertGreaterThan(applyItem(state, ordinary.id)?.name.count ?? 0, 0)
        XCTAssertEqual(state.stats.itemsUsed, 2)
    }

    /// У каждой находки в комнате своё имя.
    func test_у_каждой_находки_в_комнате_своё_имя() throws {
        let state = createGameState(seed: 12)
        startWave(state, 1)
        updateWaves(state, 2)
        let names = Set(state.items.map(\.kind))
        XCTAssertEqual(names.count, 15)
        let pickup = try XCTUnwrap(applyItem(state, state.items[0].id))
        XCTAssertGreaterThan(pickup.name.count, 0)
    }

    /// Во всех трёх комнатах сорок пять разных вещей.
    func test_во_всех_трёх_комнатах_сорок_пять_разных_вещей() {
        let all = RoomId.allCases.flatMap { FINDS.roomFinds[$0] ?? [] }
        XCTAssertEqual(all.count, 90)
        XCTAssertEqual(Set(all).count, 90)
    }
}
