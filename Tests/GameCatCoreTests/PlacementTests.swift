/**
 Появление врагов: из-под мебели, а не с края экрана.

 Порт `tests/core/placement.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class PlacementTests: XCTestCase {
    /// Есть ли мебель в точке комнаты.
    private func onFurniture(_ room: RoomId, _ x: Double, _ y: Double) -> Bool {
        FURNITURE.rects(room).contains { rect in
            x >= rect.x && x <= rect.x + rect.w && y >= rect.y && y <= rect.y + rect.h
        }
    }

    /// В каждой комнате есть выходы из-под мебели.
    func test_в_каждой_комнате_есть_выходы_из_под_мебели() {
        for room in Campaign.legacyRooms {
            XCTAssertGreaterThan(FURNITURE.exits(room).count, 0)
        }
    }

    /// Выход лежит на границе мебели и пола.
    func test_выход_лежит_на_границе_мебели_и_пола() {
        for room in Campaign.legacyRooms {
            for edge in FURNITURE.exits(room) {
                let middle = (edge.from + edge.to) / 2
                let out = outwardDirection(edge)
                let onEdge = edge.axis == .x
                    ? Vec(x: middle, y: edge.line)
                    : Vec(x: edge.line, y: middle)
                let inside = Vec(x: onEdge.x - out.x * 4, y: onEdge.y - out.y * 4)
                let outside = Vec(x: onEdge.x + out.x * 4, y: onEdge.y + out.y * 4)
                // По одну сторону кромки мебель, по другую — пол.
                XCTAssertTrue(onFurniture(room, inside.x, inside.y))
                XCTAssertFalse(onFurniture(room, outside.x, outside.y))
            }
        }
    }

    /// Выходы не на краю экрана.
    func test_выходы_не_на_краю_экрана() {
        for room in Campaign.legacyRooms {
            for edge in FURNITURE.exits(room) {
                XCTAssertGreaterThan(edge.line, 0)
                XCTAssertLessThan(
                    edge.line,
                    edge.axis == .x ? SCREEN.height : SCREEN.width
                )
                XCTAssertGreaterThanOrEqual(edge.from, 0)
                XCTAssertLessThanOrEqual(
                    edge.to,
                    edge.axis == .x ? SCREEN.width : SCREEN.height
                )
            }
        }
    }

    /// Враг появляется за кромкой мебели.
    func test_враг_появляется_за_кромкой_мебели() {
        let rng = Rng(seed: 7)
        for room in Campaign.legacyRooms {
            for _ in 0..<20 {
                guard let place = randomSpawnPlace(rng, room, .mouse) else {
                    XCTFail("Место появления не найдено")
                    continue
                }
                let value = place.edge.axis == .x ? place.y : place.x
                XCTAssertTrue(behindEdge(value, place.edge))
            }
        }
    }

    /// Враг появляется далеко от кота.
    func test_враг_появляется_далеко_от_кота() {
        let rng = Rng(seed: 11)
        for room in Campaign.legacyRooms {
            for _ in 0..<20 {
                guard let place = randomSpawnPlace(rng, room, .mouse) else {
                    XCTFail("Место появления не найдено")
                    continue
                }
                let distance = jsHypot(place.x - SCREEN.catX, place.y - SCREEN.catY)
                XCTAssertGreaterThanOrEqual(distance, 300)
            }
        }
    }

    /// Враг выходит из-под мебели и бежит вдоль неё к коту.
    func test_враг_выходит_из_под_мебели_и_бежит_вдоль_неё_к_коту() throws {
        let state = createGameState(seed: 3)
        state.phase = .fight
        state.wave.room = .kitchen
        let place = try XCTUnwrap(randomSpawnPlace(Rng(seed: 5), .kitchen, .mouse))
        let enemy = spawnEnemy(
            state,
            .mouse,
            place.x,
            place.y,
            edge: place.edge,
            rail: place.rail
        )

        // Точка вдоль мебели: она дальше от кота, чем сам выход.
        advance(state, 0.2)
        // Враг выбрался из-за кромки и ползёт вдоль мебели, а не к коту сразу.
        XCTAssertFalse(behindEdge(place.edge.axis == .x ? enemy.y : enemy.x, place.edge))
        XCTAssertNotNil(enemy.rail)
    }

    /// Враг вылезает из-под мебели и потом ползёт к коту.
    func test_враг_вылезает_из_под_мебели_и_потом_ползёт_к_коту() throws {
        let state = createGameState(seed: 3)
        state.phase = .fight
        state.wave.room = .kitchen
        let place = try XCTUnwrap(randomSpawnPlace(Rng(seed: 5), .kitchen, .mouse))
        let enemy = spawnEnemy(state, .mouse, place.x, place.y, edge: place.edge)

        let startX = enemy.x
        let startY = enemy.y
        advance(state, 1)
        // За секунду враг выбрался из-за кромки.
        XCTAssertFalse(behindEdge(place.edge.axis == .x ? enemy.y : enemy.x, place.edge))
        // И двинулся в сторону кота.
        let toCat = jsHypot(SCREEN.catX - enemy.x, SCREEN.catY - enemy.y)
        let fromStart = jsHypot(SCREEN.catX - startX, SCREEN.catY - startY)
        XCTAssertLessThan(toCat, fromStart)
    }

    /// Рельс бега проходит за силуэтом врага.
    func test_рельс_бега_проходит_за_силуэтом_врага() throws {
        for room in Campaign.legacyRooms {
            for kind in [EnemyKind.mouse, .rat] {
                let rng = Rng(seed: 3)
                for _ in 0..<10 {
                    let place = try XCTUnwrap(randomSpawnPlace(rng, room, kind))
                    let edge = place.edge
                    let railValue = edge.axis == .x ? place.rail.y : place.rail.x
                    // Рельс дальше силуэта: иначе враг, который бежит вдоль мебели,
                    // всё время пересекает кромку, и его срезает.
                    XCTAssertGreaterThanOrEqual(
                        abs(railValue - edge.line),
                        ENEMIES.def(kind).spriteHalf
                    )
                }
            }
        }
    }

    /// Враг выходит из-под кромки целиком, а не только центром.
    func test_враг_выходит_из_под_кромки_целиком() throws {
        let state = createGameState(seed: 3)
        state.phase = .fight
        state.wave.room = .kitchen
        let place = try XCTUnwrap(randomSpawnPlace(Rng(seed: 5), .kitchen, .mouse))
        let enemy = spawnEnemy(
            state,
            .mouse,
            place.x,
            place.y,
            edge: place.edge,
            rail: place.rail
        )
        advance(state, 1)
        let value = place.edge.axis == .x ? enemy.y : enemy.x
        XCTAssertTrue(clearedEdge(value, place.edge, ENEMIES.mouse.spriteHalf))
    }

    /// Враг, бегущий вдоль мебели, не попадает под неё.
    func test_враг_бегущий_вдоль_мебели_не_попадает_под_неё() throws {
        for room in Campaign.legacyRooms {
            for kind in [EnemyKind.mouse, .cockroach, .rat] {
                let half = ENEMIES.def(kind).spriteHalf
                let rng = Rng(seed: 17)
                for _ in 0..<60 {
                    let place = try XCTUnwrap(randomSpawnPlace(rng, room, kind))
                    // Рельс и силуэт врага на рельсе не должны попадать под мебель:
                    // иначе слой мебели спрятал бы бегущего врага.
                    XCTAssertFalse(onFurniture(room, place.rail.x, place.rail.y))
                    for dx in [-half, 0, half] {
                        for dy in [-half, 0, half] {
                            XCTAssertFalse(onFurniture(room, place.rail.x + dx, place.rail.y + dy))
                        }
                    }
                }
            }
        }
    }

    /// Дошёл до рельса — больше не привязан к мебели.
    func test_дошёл_до_рельса_больше_не_привязан_к_мебели() throws {
        let state = createGameState(seed: 3)
        state.phase = .fight
        state.wave.room = .kitchen
        let place = try XCTUnwrap(randomSpawnPlace(Rng(seed: 5), .kitchen, .mouse))
        let enemy = spawnEnemy(
            state,
            .mouse,
            place.x,
            place.y,
            edge: place.edge,
            rail: place.rail
        )
        advance(state, 12)
        XCTAssertNil(enemy.rail)
        XCTAssertNil(enemy.edge)
    }
}
