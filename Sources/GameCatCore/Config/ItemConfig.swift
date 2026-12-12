/**
 Находки комнаты: 45 уникальных вещей — по 15 в каждой комнате.
 Раздел дизайна 6.4.

 У каждой находки свой вид, своё имя и своё содержимое: в комнате не бывает
 двух одинаковых вещей. Содержимое задано самим предметом, поэтому игрок
 ищет конкретную вещь, а не «любую находку».

 Второй раздел файла — справочник предметов еды для листа образцов: это
 иконки пакета арта, в самой игре находки выглядят иначе.
 */

/* ---------------------------------------------------------------- находки */

/// Идентификатор находки. Он же имя файла спрайта.
public typealias FindKind = String

/// Что находка даёт коту.
public struct FindDef: Sendable {
    /// Вид находки: он же идентификатор спрайта.
    public let kind: FindKind
    /// Название для интерфейса.
    public let name: String
    /// Комната, в которой вещь лежит.
    public let room: RoomId
    /// Сколько сытости даёт.
    public let hunger: Double
    /// Сколько здоровья даёт.
    public let health: Double
    /// Бафф, если вещь его даёт: вид, длительность и множитель эффекта.
    public let buff: BuffDef?

    public init(
        kind: FindKind,
        name: String,
        room: RoomId,
        hunger: Double,
        health: Double,
        buff: BuffDef?
    ) {
        self.kind = kind
        self.name = name
        self.room = room
        self.hunger = hunger
        self.health = health
        self.buff = buff
    }
}

/// Место находки на мебели.
public struct FindSpot: Sendable {
    /// Центр кадра 24 × 24 в пикселях фона комнаты 270 × 480.
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

/**
 Все находки игры: 45 штук, по 15 на комнату.

 Расклад каждой комнаты одинаков по правилам: 3 временных баффа
 (разгон, сытость, опыт ×2), 3 пополнения сытости, 1 лечебная вещь и
 8 обычных находок. Обычные находки дают только очки, но у каждой своё
 имя и свой вид.
 */
public enum FINDS {
    /// Баффы находок: у каждого вида свой предмет и своя длительность.
    private static let haste = BuffDef(kind: .haste, duration: 8, strength: 2)
    private static let full = BuffDef(kind: .full, duration: 10, strength: 1)
    private static let doubleXp = BuffDef(kind: .doubleXp, duration: 10, strength: 2)

    /// Все находки игры.
    // В новых сценах это слоты наград. Видимые имена и положения определяет RoomArtwork.
    public static let all: [FindDef] = legacy + Campaign.annex.flatMap { rule in
        legacy.filter { $0.room == .kitchen }.enumerated().map { index, template in
            FindDef(kind: rule.id.rawValue + "-reward-\(index)",
                    name: ROOM_NAMES.name(rule.id) + " · \(index + 1)", room: rule.id,
                    hunger: template.hunger, health: template.health, buff: template.buff)
        }
    }

    public static let legacy: [FindDef] = [
        // Кухня.
        FindDef(kind: "kitchen-mint", name: "Кошачья мята", room: .kitchen, hunger: 0, health: 0, buff: haste),
        FindDef(kind: "kitchen-milk", name: "Тёплое молоко", room: .kitchen, hunger: 0, health: 0, buff: full),
        FindDef(kind: "kitchen-compass", name: "Старый компас", room: .kitchen, hunger: 0, health: 0, buff: doubleXp),
        FindDef(kind: "kitchen-fish", name: "Свежая рыбка", room: .kitchen, hunger: 35, health: 0, buff: nil),
        FindDef(kind: "kitchen-honey", name: "Медовый горшочек", room: .kitchen, hunger: 30, health: 0, buff: nil),
        FindDef(kind: "kitchen-cookies", name: "Коробка печенья", room: .kitchen, hunger: 25, health: 0, buff: nil),
        FindDef(kind: "kitchen-vitamin", name: "Витаминка", room: .kitchen, hunger: 0, health: 25, buff: nil),
        FindDef(kind: "kitchen-tea", name: "Чайная заварка", room: .kitchen, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "kitchen-spoon", name: "Деревянная ложка", room: .kitchen, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "kitchen-pan", name: "Чугунная сковорода", room: .kitchen, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "kitchen-board", name: "Разделочная доска", room: .kitchen, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "kitchen-grinder", name: "Кофемолка", room: .kitchen, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "kitchen-lid", name: "Крышка от кастрюли", room: .kitchen, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "kitchen-pot", name: "Глиняный горшочек", room: .kitchen, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "kitchen-towel", name: "Льняное полотенце", room: .kitchen, hunger: 0, health: 0, buff: nil),
        // Кладовая.
        FindDef(kind: "pantry-cinnamon", name: "Коричная трубочка", room: .pantry, hunger: 0, health: 0, buff: haste),
        FindDef(kind: "pantry-jam", name: "Банка варенья", room: .pantry, hunger: 0, health: 0, buff: full),
        FindDef(kind: "pantry-hourglass", name: "Песочные часы", room: .pantry, hunger: 0, health: 0, buff: doubleXp),
        FindDef(kind: "pantry-cheese", name: "Сыр", room: .pantry, hunger: 30, health: 0, buff: nil),
        FindDef(kind: "pantry-driedfish", name: "Сушёная рыбка", room: .pantry, hunger: 40, health: 0, buff: nil),
        FindDef(kind: "pantry-pickles", name: "Солёные огурцы", room: .pantry, hunger: 25, health: 0, buff: nil),
        FindDef(kind: "pantry-vitamin", name: "Пузырёк с витаминами", room: .pantry, hunger: 0, health: 25, buff: nil),
        FindDef(kind: "pantry-mill", name: "Каменная мельница", room: .pantry, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "pantry-tray", name: "Старый поднос", room: .pantry, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "pantry-can", name: "Медная лейка", room: .pantry, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "pantry-rollingpin", name: "Скалка", room: .pantry, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "pantry-basket", name: "Плетёная корзинка", room: .pantry, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "pantry-tin", name: "Жестяная банка", room: .pantry, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "pantry-tongs", name: "Кузнечные клещи", room: .pantry, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "pantry-cloth", name: "Льняная салфетка", room: .pantry, hunger: 0, health: 0, buff: nil),
        // Чердак.
        FindDef(kind: "attic-mouse", name: "Войлочная мышь", room: .attic, hunger: 0, health: 0, buff: haste),
        FindDef(kind: "attic-honey", name: "Горшочек с мёдом", room: .attic, hunger: 0, health: 0, buff: full),
        FindDef(kind: "attic-telescope", name: "Подзорная труба", room: .attic, hunger: 0, health: 0, buff: doubleXp),
        FindDef(kind: "attic-sausage", name: "Колбаса", room: .attic, hunger: 40, health: 0, buff: nil),
        FindDef(kind: "attic-sourcream", name: "Горшочек сметаны", room: .attic, hunger: 30, health: 0, buff: nil),
        FindDef(kind: "attic-apples", name: "Сушёные яблоки", room: .attic, hunger: 25, health: 0, buff: nil),
        FindDef(kind: "attic-vitamin", name: "Баночка витаминов", room: .attic, hunger: 0, health: 25, buff: nil),
        FindDef(kind: "attic-book", name: "Пыльная книга", room: .attic, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "attic-lantern", name: "Старый фонарь", room: .attic, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "attic-doll", name: "Тряпичная кукла", room: .attic, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "attic-glasses", name: "Старые очки", room: .attic, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "attic-frame", name: "Пустая рамка", room: .attic, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "attic-block", name: "Деревянный кубик", room: .attic, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "attic-figurine", name: "Фарфоровая статуэтка", room: .attic, hunger: 0, health: 0, buff: nil),
        FindDef(kind: "attic-keys", name: "Связка ключей", room: .attic, hunger: 0, health: 0, buff: nil),
    ]

    /// Находки каждой комнаты: пятнадцать, и ни одна не повторяется.
    public static let roomFinds: [RoomId: [FindKind]] = {
        var result: [RoomId: [FindKind]] = [:]
        for room in RoomId.allCases {
            result[room] = all.filter { $0.room == room }.map(\.kind)
        }
        return result
    }()

    /**
     Пятнадцать мест комнаты в координатах арта 270 × 480.

     Места фиксированы: вещь всегда лежит на своём месте, а набор вещей на
     местах меняется от партии к партии. Зоны нажатия соседних мест не
     перекрываются, отступ от шкал, края холста и карточки справки есть —
     это проверяет `tests/core/item-spots.test.ts`.
     */
    public static let spots: [RoomId: [FindSpot]] = [
        .kitchen: [
            FindSpot(x: 16, y: 172), FindSpot(x: 33, y: 205), FindSpot(x: 36, y: 238),
            FindSpot(x: 18, y: 268), FindSpot(x: 26, y: 302), FindSpot(x: 34, y: 336),
            FindSpot(x: 18, y: 368), FindSpot(x: 30, y: 398), FindSpot(x: 22, y: 432),
            FindSpot(x: 16, y: 462), FindSpot(x: 211, y: 330), FindSpot(x: 211, y: 362),
            FindSpot(x: 238, y: 378), FindSpot(x: 200, y: 398), FindSpot(x: 240, y: 420),
        ],
        .pantry: [
            FindSpot(x: 16, y: 172), FindSpot(x: 32, y: 205), FindSpot(x: 16, y: 255),
            FindSpot(x: 18, y: 310), FindSpot(x: 22, y: 352), FindSpot(x: 44, y: 380),
            FindSpot(x: 18, y: 412), FindSpot(x: 240, y: 172), FindSpot(x: 252, y: 202),
            FindSpot(x: 238, y: 262), FindSpot(x: 252, y: 290), FindSpot(x: 238, y: 318),
            FindSpot(x: 188, y: 356), FindSpot(x: 212, y: 400), FindSpot(x: 243, y: 398),
        ],
        .attic: [
            FindSpot(x: 36, y: 172), FindSpot(x: 16, y: 196), FindSpot(x: 32, y: 224),
            FindSpot(x: 16, y: 252), FindSpot(x: 18, y: 300), FindSpot(x: 36, y: 392),
            FindSpot(x: 16, y: 452), FindSpot(x: 248, y: 190), FindSpot(x: 240, y: 235),
            FindSpot(x: 252, y: 280), FindSpot(x: 238, y: 320), FindSpot(x: 196, y: 378),
            FindSpot(x: 240, y: 390), FindSpot(x: 235, y: 440), FindSpot(x: 176, y: 440),
        ],
    ]

    /// Находка по её виду.
    public static func def(_ kind: FindKind) -> FindDef? {
        all.first { $0.kind == kind }
    }
}

/* ------------------------------------------------- предметы для галереи */

/// Вид иконки предмета еды в пакете арта.
public enum ItemKind: String, CaseIterable, Sendable, Codable {
    case fish
    case milk
    case catnip
    case vitamin
    case cheese
    case driedFish
    case valerian
    case sausage
    case sourCream
}

/// Награда за предмет: вид иконки еды или обычная находка.
public enum ItemReward: String, CaseIterable, Sendable, Codable {
    case fish
    case milk
    case catnip
    case vitamin
    case cheese
    case driedFish
    case valerian
    case sausage
    case sourCream
    case ordinary
}

/// Бытовой силуэт из пакета арта: тарелка, кружка, банка и прочие.
public enum ItemSprite: String, CaseIterable, Sendable, Codable {
    case plate
    case cup
    case jar
    case sack
    case box
    case spool
}

/// Иконка предмета еды: как выглядит и что даёт.
public struct ItemDef: Sendable {
    /// Вид предмета.
    public let kind: ItemReward
    /// Название для интерфейса.
    public let name: String
    /// В каких комнатах предмет лежит.
    public let rooms: [RoomId]
    /// Сколько сытости даёт.
    public let hunger: Double
    /// Сколько здоровья даёт.
    public let health: Double
    /// Бафф, если предмет его даёт: вид, длительность и множитель эффекта.
    public let buff: BuffDef?

    public init(
        kind: ItemReward,
        name: String,
        rooms: [RoomId],
        hunger: Double,
        health: Double,
        buff: BuffDef?
    ) {
        self.kind = kind
        self.name = name
        self.rooms = rooms
        self.hunger = hunger
        self.health = health
        self.buff = buff
    }
}

/// Иконки предметов еды: ими наполнен лист образцов.
public enum ITEMS {
    /// Все предметы еды.
    public static let all: [ItemDef] = [
        ItemDef(kind: .fish, name: "Рыбка", rooms: [.kitchen], hunger: 35, health: 0, buff: nil),
        ItemDef(kind: .milk, name: "Молоко", rooms: [.kitchen], hunger: 25, health: 0, buff: nil),
        ItemDef(
            kind: .catnip,
            name: "Кошачья мята",
            rooms: [.kitchen, .attic],
            hunger: 0,
            health: 0,
            buff: BuffDef(kind: .haste, duration: 8, strength: 2)
        ),
        ItemDef(
            kind: .vitamin,
            name: "Витаминка",
            rooms: [.kitchen, .pantry, .attic],
            hunger: 0,
            health: 25,
            buff: nil
        ),
        ItemDef(kind: .cheese, name: "Сыр", rooms: [.pantry], hunger: 30, health: 0, buff: nil),
        ItemDef(kind: .driedFish, name: "Сушёная рыбка", rooms: [.pantry], hunger: 40, health: 0, buff: nil),
        ItemDef(
            kind: .valerian,
            name: "Валерьянка",
            rooms: [.pantry, .attic],
            hunger: 0,
            health: 0,
            buff: BuffDef(kind: .full, duration: 10, strength: 1)
        ),
        ItemDef(kind: .sausage, name: "Колбаса", rooms: [.attic], hunger: 40, health: 0, buff: nil),
        ItemDef(kind: .sourCream, name: "Сметана", rooms: [.attic], hunger: 30, health: 0, buff: nil),
    ]

    /// Обычная находка без отдельной иконки еды.
    public static let ordinary = ItemDef(
        kind: .ordinary,
        name: "Находка",
        rooms: [.kitchen, .pantry, .attic],
        hunger: 0,
        health: 0,
        buff: nil
    )
}

/// Обычная находка без отдельной иконки еды.
///
/// Контракт сводит `ORDINARY_ITEM` к `ITEMS`; здесь предмет продублирован
/// под именем из контракта.
public enum ORDINARY_ITEM {
    /// Обычная находка без отдельной иконки еды.
    public static let def: ItemDef = ITEMS.ordinary
}
