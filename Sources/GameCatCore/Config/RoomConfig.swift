/** Комнаты и их порядок. Раздел дизайна 6.5. */

/// Комната.
public enum RoomId: String, CaseIterable, Sendable, Codable {
    case kitchen
    case pantry
    case attic
    case library
    case workshop
    case greenhouse
}

/// Комнаты по порядку прохождения.
public enum ROOM_IDS {
    /// Все комнаты по порядку.
    public static let all: [RoomId] = RoomId.allCases
}

/// Названия комнат.
public enum ROOM_NAMES {
    /// Название комнаты для интерфейса.
    public static let names: [RoomId: String] = [
        .kitchen: "Кухня",
        .pantry: "Кладовая",
        .attic: "Чердак",
        .library: "Библиотека", .workshop: "Мастерская", .greenhouse: "Оранжерея",
    ]

    /// Название комнаты для интерфейса.
    public static func name(_ room: RoomId) -> String {
        names[room] ?? ""
    }
}

/// Прямоугольник мебели в логических координатах стандартного экрана 540×960.
public struct FurnitureRect: Sendable {
    public let x: Double
    public let y: Double
    public let w: Double
    public let h: Double

    public init(x: Double, y: Double, w: Double, h: Double) {
        self.x = x
        self.y = y
        self.w = w
        self.h = h
    }
}

/// Ось кромки мебели.
public enum EdgeAxis: String, CaseIterable, Sendable, Codable {
    /// Кромка идёт по x, линия кромки — это y.
    case x
    /// Кромка идёт по y, линия кромки — это x.
    case y
}

/**
 Кромка мебели: граница, за которой стоит мебель.

 Враг появляется на кромке и выползает на пол, поэтому кромка — это главное
 место появления врагов в комнате.

 Ось кромки — `x`, когда мебель сверху или снизу: кромка идёт по x, а линия
 кромки — это y. Ось `y` — когда мебель сбоку: кромка идёт по y, линия — x.
 Сторона `-1` значит, что мебель лежит за линией, с меньшими координатами,
 `+1` — с большими. Отрезок кромки — `from`…`to` вдоль своей оси.
 */
public struct FurnitureEdge: Sendable, Codable {
    /// Ось кромки: `x` — кромка идёт по x, `y` — по y.
    public let axis: EdgeAxis
    /// Линия кромки: для `x` — это y, для `y` — это x.
    public let line: Double
    /// Сторона мебели: `-1` — с меньшими координатами, `+1` — с большими.
    public let side: Int
    /// Начало отрезка кромки.
    public let from: Double
    /// Конец отрезка кромки.
    public let to: Double

    public init(axis: EdgeAxis, line: Double, side: Int, from: Double, to: Double) {
        self.axis = axis
        self.line = line
        self.side = side
        self.from = from
        self.to = to
    }
}

/**
 Мебель комнат перекрывает врагов. Места для вещей сверху заданы отдельно.

 Числа — в логических координатах стандартного экрана 540×960; при другом
 размере комнаты они масштабируются пропорционально.

 Прямоугольники сняты с фонов пакета редизайна: комната 270×480 умножается на
 два, поэтому мебель по краям кадра занимает примерно пятую часть поля с
 каждой стороны, а середина остаётся свободной для кота и врагов.

 Прямоугольники идут по краю настоящей мебели на картинке, а не по общей
 рамке комнаты. От этого зависит вид: слой мебели рисуется поверх врагов по
 этим прямоугольникам, и враг, который проходит за стулом или столом, должен
 пройти позади них. Прямоугольник, захватывающий лишний пол, спрятал бы
 врага на ровном месте.
 */
public enum FURNITURE {
    /// Прямоугольники мебели по комнатам.
    public static let byRoom: [RoomId: [FurnitureRect]] = [
        // Кухня: полки и тумба с раковиной сверху, холодильник и полки слева, плита,
        // шкаф и стол справа, табурет у стола.
        .kitchen: [
            FurnitureRect(x: -20, y: -20, w: 580, h: 240),
            FurnitureRect(x: -20, y: -20, w: 120, h: 1000),
            FurnitureRect(x: 405, y: 200, w: 155, h: 780),
            FurnitureRect(x: 362, y: 775, w: 68, h: 205),
        ],
        // Кладовая: полки под верхним краем, ящики и бочка слева, полки справа,
        // стол с мешками в правом нижнем углу.
        .pantry: [
            FurnitureRect(x: -20, y: -20, w: 580, h: 220),
            FurnitureRect(x: -20, y: -20, w: 100, h: 1000),
            FurnitureRect(x: 420, y: 180, w: 140, h: 800),
            FurnitureRect(x: -20, y: 700, w: 160, h: 280),
            FurnitureRect(x: 350, y: 690, w: 210, h: 290),
        ],
        // Чердак: сундук и письма сверху, полки и коробки слева, лампа и ткани
        // справа, стол с швейной машинкой и корзиной в правом нижнем углу.
        .attic: [
            FurnitureRect(x: -20, y: -20, w: 580, h: 160),
            FurnitureRect(x: -20, y: -20, w: 110, h: 1000),
            FurnitureRect(x: 420, y: 120, w: 140, h: 860),
            FurnitureRect(x: 300, y: 730, w: 260, h: 250),
        ],
    ]

    /// Шаг, с которым проверяют кромку, px.
    private static let edgeStep: Double = 4

    /// Минимальная длина куска кромки, px: короткие обрезки не годятся.
    private static let edgeMinLength: Double = 48

    /// Насколько от кромки проверяют, что там пол, px.
    private static let edgeProbe: Double = 3

    /// Прямоугольники мебели комнаты.
    public static func rects(_ room: RoomId) -> [FurnitureRect] {
        byRoom[room] ?? []
    }

    /**
     Выходы из-под мебели в комнате: куски кромки, за которыми стоит мебель.

     Кромка берётся из прямоугольников мебели: её нижний край (мебель сверху,
     враг выходит вниз) и боковые края (мебель сбоку, враг выходит вбок).
     Верхний край не берётся: выход из-под верхнего края означал бы, что враг
     появляется поверх мебели.

     Кусок кромки годится, только если сразу за ним пол: если там снова мебель,
     выхода нет.

     - Parameter room: комната.
     */
    public static func exits(_ room: RoomId) -> [FurnitureEdge] {
        exitsByRoom[room] ?? []
    }

    /// Выходы комнат: считаются один раз и запоминаются.
    private static let exitsByRoom: [RoomId: [FurnitureEdge]] = buildExits()

    private static func buildExits() -> [RoomId: [FurnitureEdge]] {
        var result: [RoomId: [FurnitureEdge]] = [:]
        for room in RoomId.allCases {
            let furniture = rects(room)
            var edges: [FurnitureEdge] = []
            for rect in furniture {
                // Нижний край: мебель сверху, враг выходит вниз, на пол.
                addEdge(
                    &edges,
                    furniture: furniture,
                    edge: FurnitureEdge(
                        axis: .x,
                        line: rect.y + rect.h,
                        side: -1,
                        from: rect.x,
                        to: rect.x + rect.w
                    )
                )
                // Правый край: мебель слева, враг выходит вправо.
                addEdge(
                    &edges,
                    furniture: furniture,
                    edge: FurnitureEdge(
                        axis: .y,
                        line: rect.x + rect.w,
                        side: -1,
                        from: rect.y,
                        to: rect.y + rect.h
                    )
                )
                // Левый край: мебель справа, враг выходит влево.
                addEdge(
                    &edges,
                    furniture: furniture,
                    edge: FurnitureEdge(
                        axis: .y,
                        line: rect.x,
                        side: 1,
                        from: rect.y,
                        to: rect.y + rect.h
                    )
                )
            }
            result[room] = edges
        }
        return result
    }

    /**
     Добавляет кусок кромки, если сразу за ним пол.

     - Parameters:
       - edges: список выходов комнаты.
       - furniture: прямоугольники мебели комнаты.
       - edge: кромка, которую проверяют.
     */
    private static func addEdge(
        _ edges: inout [FurnitureEdge],
        furniture: [FurnitureRect],
        edge: FurnitureEdge
    ) {
        // Кромка за краем экрана не годится: за ней нечего видеть.
        let lineMax = edge.axis == .x ? SCREEN.height : SCREEN.width
        if edge.line < 0 || edge.line > lineMax { return }

        let segmentMax = edge.axis == .x ? SCREEN.width : SCREEN.height
        let from = max(edge.from, 0)
        let to = min(edge.to, segmentMax)
        if to - from < edgeMinLength { return }

        var start: Double?
        var t = from
        while t <= to {
            let free = isFreeFloor(furniture: furniture, edge: edge, t: t)
            if free && start == nil { start = t }
            if !free, let begin = start {
                pushSegment(&edges, edge: edge, from: begin, to: min(t, to))
                start = nil
            }
            t += edgeStep
        }
        if let begin = start {
            pushSegment(&edges, edge: edge, from: begin, to: to)
        }
    }

    /**
     Добавляет отрезок кромки, если он достаточно длинный.

     - Parameters:
       - edges: список выходов комнаты.
       - edge: кромка.
       - from: начало отрезка.
       - to: конец отрезка.
     */
    private static func pushSegment(
        _ edges: inout [FurnitureEdge],
        edge: FurnitureEdge,
        from: Double,
        to: Double
    ) {
        if to - from < edgeMinLength { return }
        edges.append(
            FurnitureEdge(axis: edge.axis, line: edge.line, side: edge.side, from: from, to: to)
        )
    }

    /**
     Пол ли сразу за кромкой в этой точке.

     - Parameters:
       - furniture: прямоугольники мебели комнаты.
       - edge: кромка.
       - t: точка на кромке.
     */
    private static func isFreeFloor(
        furniture: [FurnitureRect],
        edge: FurnitureEdge,
        t: Double
    ) -> Bool {
        let probeX: Double
        let probeY: Double
        if edge.axis == .x {
            probeX = t
            probeY = edge.side < 0 ? edge.line + edgeProbe : edge.line - edgeProbe
        } else {
            probeX = edge.side < 0 ? edge.line + edgeProbe : edge.line - edgeProbe
            probeY = t
        }
        if probeX < 0 || probeX > SCREEN.width { return false }
        if probeY < 0 || probeY > SCREEN.height { return false }
        return !furniture.contains { rect in
            probeX >= rect.x
                && probeX <= rect.x + rect.w
                && probeY >= rect.y
                && probeY <= rect.y + rect.h
        }
    }
}

/// Вид узора пола.
public enum FloorPatternKind: String, CaseIterable, Sendable, Codable {
    case checker
    case plain
    case boards
}

/// Узор пола комнаты: вид и шаг.
public struct FloorPattern: Sendable {
    /// Вид узора.
    public let kind: FloorPatternKind
    /// Шаг узора, px.
    public let tile: Double

    public init(kind: FloorPatternKind, tile: Double) {
        self.kind = kind
        self.tile = tile
    }
}

/// Узор пола по комнатам. Дизайн 6.5: кухня — плитка, кладовая — бетон, чердак — доски.
public enum FLOOR_PATTERN {
    /// Узор пола каждой комнаты.
    public static let byRoom: [RoomId: FloorPattern] = [
        .kitchen: FloorPattern(kind: .checker, tile: 45),
        .pantry: FloorPattern(kind: .plain, tile: 0),
        .attic: FloorPattern(kind: .boards, tile: 46),
    ]

    /// Узор пола комнаты.
    public static func pattern(_ room: RoomId) -> FloorPattern {
        byRoom[room] ?? FloorPattern(kind: .plain, tile: 0)
    }
}

/// Порядок внутри главы задаёт маршрут, награды и момент победы.
public struct RoomRule: Sendable {
    public let id: RoomId
    public let wave: Int
    public let age: CatAge
    public let interval: Double
    public let enemyLimit: Int
    public let bossAfter: Int?
    public var goal: Int { FINDS.roomFinds[id]?.count ?? 0 }
}

public enum Campaign {
    public static let home = [
        RoomRule(id: .kitchen, wave: 1, age: .kitten, interval: 3, enemyLimit: 3, bossAfter: nil),
        RoomRule(id: .pantry, wave: 6, age: .teen, interval: 2.5, enemyLimit: 4, bossAfter: nil),
        RoomRule(id: .attic, wave: 11, age: .adult, interval: 2, enemyLimit: 5, bossAfter: 10),
    ]

    public static let annex = [
        RoomRule(id: .library, wave: 16, age: .teen, interval: 3, enemyLimit: 3, bossAfter: nil),
        RoomRule(id: .workshop, wave: 21, age: .adult, interval: 2.5, enemyLimit: 4, bossAfter: nil),
        RoomRule(id: .greenhouse, wave: 26, age: .senior, interval: 2, enemyLimit: 5, bossAfter: 10),
    ]
    public static let chapters = [home, annex]
    public static let legacyRooms = home.map(\.id)

    public static func chapter(of room: RoomId) -> [RoomRule] {
        chapters.first { $0.contains { $0.id == room } } ?? []
    }

    /// Между главами требуется отдельный старт.
    public static func unlockAfter(_ room: RoomId) -> RoomId? {
        let all = chapters.joined()
        return all.drop(while: { $0.id != room }).dropFirst().first?.id
    }

    public static func route(from room: RoomId) -> [RoomRule] {
        Array(chapter(of: room).drop { $0.id != room })
    }

    public static func rule(_ room: RoomId) -> RoomRule {
        chapter(of: room).first { $0.id == room }!
    }

    public static func next(_ room: RoomId) -> RoomId? {
        route(from: room).dropFirst().first?.id
    }

    public static func medals(_ difficulty: DifficultyId) -> Int {
        switch difficulty {
        case .easy: 1
        case .normal: 2
        case .hard: 3
        }
    }
}
