/**
 Геометрия мест находок: зоны нажатия не перекрываются и не залезают под
 шкалы, границу холста и карточку справки. План этапа 1.

 Тут же проверка уникальности: в комнате пятнадцать разных вещей, и у
 каждой свой спрайт.

 Порт `tests/core/item-spots.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class ItemSpotsTests: XCTestCase {
    /// Радиус нажатия вокруг спрайта: зона нажатия целиком.
    private let r = SCREEN.itemHitRadius

    /// Нижняя граница шкал: под ней находки стоять не могут.
    private var hudBottom: Double {
        max(
            HUD.counter.y + HUD.counter.h,
            HUD.hint.y + HUD.hint.h,
            HUD.ball.y + HUD.ball.h,
            HUD.score.y + HUD.score.h
        )
    }

    /**
     Прямоугольник карточки справки о враге.

     В оригинале это константа игрового слоя (`src/game/help.ts`), в порт ядра
     она не входит: карточка-spравки рисуется приложением. Значение продублировано
     здесь, чтобы проверка «находка не попадает под карточку» осталась рабочей.
     */
    private let helpCard = (x: 20.0, y: 176.0, w: 500.0, h: 132.0)

    /// Есть ли мебель в точке комнаты.
    private func onFurniture(_ room: RoomId, _ x: Double, _ y: Double) -> Bool {
        FURNITURE.rects(room).contains { rect in
            x >= rect.x && x <= rect.x + rect.w && y >= rect.y && y <= rect.y + rect.h
        }
    }

    /// В каждой комнате ровно пятнадцать мест.
    func test_в_каждой_комнате_ровно_пятнадцать_мест() {
        for room in Campaign.legacyRooms {
            XCTAssertEqual(FINDS.spots[room]?.count, 15)
        }
    }

    /// Места в комнате не повторяются.
    func test_места_в_комнате_не_повторяются() {
        for room in Campaign.legacyRooms {
            let keys = (FINDS.spots[room] ?? []).map { "\($0.x):\($0.y)" }
            XCTAssertEqual(Set(keys).count, 15)
        }
    }

    /// Зоны нажатия соседних мест не перекрываются.
    func test_зоны_нажатия_соседних_мест_не_перекрываются() {
        for room in Campaign.legacyRooms {
            let points = (FINDS.spots[room] ?? []).map { Vec(x: $0.x * 2, y: $0.y * 2) }
            for i in points.indices {
                for j in points.index(after: i)..<points.count {
                    let distance = jsHypot(points[i].x - points[j].x, points[i].y - points[j].y)
                    XCTAssertGreaterThanOrEqual(distance, r * 2)
                }
            }
        }
    }

    /// Места помещаются в холст и не залезают под шкалы.
    func test_места_помещаются_в_холст_и_не_залезают_под_шкалы() {
        for room in Campaign.legacyRooms {
            for spot in FINDS.spots[room] ?? [] {
                let x = spot.x * 2
                let y = spot.y * 2
                XCTAssertGreaterThanOrEqual(x - r, 0)
                XCTAssertLessThanOrEqual(x + r, SCREEN.width)
                XCTAssertGreaterThanOrEqual(y - r, hudBottom)
                XCTAssertLessThanOrEqual(y + r, SCREEN.height)
            }
        }
    }

    /// Места не попадают под карточку справки о враге.
    func test_места_не_попадают_под_карточку_справки_о_враге() {
        for room in Campaign.legacyRooms {
            for spot in FINDS.spots[room] ?? [] {
                let x = spot.x * 2
                let y = spot.y * 2
                let outsideCard =
                    x + r < helpCard.x
                    || x - r > helpCard.x + helpCard.w
                    || y + r < helpCard.y
                    || y - r > helpCard.y + helpCard.h
                XCTAssertTrue(outsideCard)
            }
        }
    }

    /// Каждая находка лежит на мебели, а не на пустом полу.
    func test_каждая_находка_лежит_на_мебели_а_не_на_пустом_полу() {
        for room in Campaign.legacyRooms {
            for spot in FINDS.spots[room] ?? [] {
                let x = spot.x * 2
                let y = spot.y * 2
                XCTAssertTrue(
                    onFurniture(room, x, y),
                    "\(room.rawValue): \(spot.x),\(spot.y)"
                )
            }
        }
    }

    /// Вещь целиком помещается в полосу мебели и не свисает с края.
    func test_вещь_целиком_помещается_в_полосу_мебели() {
        for room in Campaign.legacyRooms {
            for spot in FINDS.spots[room] ?? [] {
                let x = spot.x * 2
                let y = spot.y * 2
                let inside = FURNITURE.rects(room).contains { rect in
                    x - r / 2 >= rect.x && x + r / 2 <= rect.x + rect.w
                        && y - r / 2 >= rect.y && y + r / 2 <= rect.y + rect.h
                }
                XCTAssertTrue(
                    inside,
                    "\(room.rawValue): \(spot.x),\(spot.y)"
                )
            }
        }
    }

    /// Счётчик прогресса помещается в шкалы.
    func test_счётчик_прогресса_помещается_в_шкалы() {
        XCTAssertLessThan(HUD.counter.y + HUD.counter.h, HUD.hint.y)
    }

    /// Все находки игры разные: сорок пять штук.
    func test_все_находки_игры_разные_сорок_пять_штук() {
        XCTAssertEqual(FINDS.all.count, 90)
        XCTAssertEqual(Set(FINDS.all.map(\.kind)).count, 90)
        XCTAssertEqual(Set(FINDS.all.map(\.name)).count, 90)
    }

    /// В каждой комнате пятнадцать своих находок.
    func test_в_каждой_комнате_пятнадцать_своих_находок() {
        for room in RoomId.allCases {
            let kinds = FINDS.roomFinds[room] ?? []
            XCTAssertEqual(kinds.count, 15)
            XCTAssertEqual(Set(kinds).count, 15)
            for kind in kinds {
                XCTAssertEqual(FINDS.def(kind)?.room, room)
            }
        }
    }

    // Проверка не перенесена: «у каждой находки свой спрайт в пакете арта».
    // Манифест пакета рисунков (`art/redesign/manifest.json`) в порт ядра не
    // входит: ядро не знает о файлах картинок.
}
