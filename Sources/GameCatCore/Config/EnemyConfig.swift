/** Типы врагов и их поведение. Раздел дизайна 6.3. */

/// Виды врагов.
public enum EnemyKind: String, CaseIterable, Sendable, Codable {
    case mouse
    case cockroach
    case poisonMouse
    case poisonCockroach
    case boostMouse
    case fullCockroach
    case goldMouse
    case rat
}

/// Баффы: «Разгон», «Сытость», «Опыт ×2».
public enum BuffKind: String, CaseIterable, Sendable, Codable {
    case haste
    case full
    case doubleXp
}

/// Бафф: вид, длительность и множитель эффекта.
public struct BuffDef: Sendable {
    /// Вид баффа.
    public let kind: BuffKind
    /// Длительность баффа, с.
    public let duration: Double
    /// Множитель эффекта.
    public let strength: Double

    public init(kind: BuffKind, duration: Double, strength: Double) {
        self.kind = kind
        self.duration = duration
        self.strength = strength
    }
}

/// Укус у кота: урон и период, с.
public struct BiteDef: Sendable {
    /// Урон за один укус.
    public let damage: Double
    /// Период между укусами, с.
    public let every: Double

    public init(damage: Double, every: Double) {
        self.damage = damage
        self.every = every
    }
}

/// Воровство сытости у кота: сколько и период, с.
public struct StealDef: Sendable {
    /// Сколько сытости уходит за один раз.
    public let hunger: Double
    /// Период между воровствами, с.
    public let every: Double

    public init(hunger: Double, every: Double) {
        self.hunger = hunger
        self.every = every
    }
}

/// Отравление при съедании: урон сразу и сколько секунд голод падает вдвое быстрее.
public struct PoisonDef: Sendable {
    /// Урон сразу.
    public let damage: Double
    /// Длительность отравления, с.
    public let duration: Double

    public init(damage: Double, duration: Double) {
        self.damage = damage
        self.duration = duration
    }
}

/// Что даёт съеденный враг.
public struct EatDef: Sendable {
    /// Сколько сытости даёт.
    public let hunger: Double
    /// Сколько опыта даёт.
    public let xp: Double

    public init(hunger: Double, xp: Double) {
        self.hunger = hunger
        self.xp = xp
    }
}

/// Описание врага.
public struct EnemyDef: Sendable {
    /// Название для интерфейса.
    public let name: String
    /// Чем враг грозит и что даёт: показывается в справке перед его появлением.
    public let threat: String
    /// Скорость движения, px/с.
    public let speed: Double
    /// Радиус врага, px: половина ширины спрайта.
    public let radius: Double
    /**
     Полуразмер силуэта врага, px: крайняя точка картинки вместе с контуром.

     Хвост мыши длинный, поэтому у мышей силуэт шире, чем игровой радиус.
     По этой величине ядро решает, когда враг перестал быть накрыт кромкой
     мебели, и насколько далеко от её края он бежит вдоль мебели.
     */
    public let spriteHalf: Double
    /// Сколько попаданий нужно, чтобы съесть.
    public let hits: Int
    /// Укус у кота: урон и период, с.
    public let bite: BiteDef?
    /// Воровство сытости у кота: сколько и период, с.
    public let steal: StealDef?
    /// Что даёт съеденный враг.
    public let eat: EatDef
    /// Отравление при съедании: урон сразу и сколько секунд голод падает вдвое быстрее.
    public let poison: PoisonDef?
    /// Бафф при съедании: вид, длительность и множитель эффекта.
    public let buff: BuffDef?

    public init(
        name: String,
        threat: String,
        speed: Double,
        radius: Double,
        spriteHalf: Double,
        hits: Int,
        bite: BiteDef?,
        steal: StealDef?,
        eat: EatDef,
        poison: PoisonDef?,
        buff: BuffDef?
    ) {
        self.name = name
        self.threat = threat
        self.speed = speed
        self.radius = radius
        self.spriteHalf = spriteHalf
        self.hits = hits
        self.bite = bite
        self.steal = steal
        self.eat = eat
        self.poison = poison
        self.buff = buff
    }
}

/// Виды врагов по порядку таблицы.
public enum ENEMY_KINDS {
    /// Все виды врагов.
    public static let all: [EnemyKind] = EnemyKind.allCases
}

/// Типы врагов и их поведение.
public enum ENEMIES {
    /// Обычная мышь.
    public static let mouse = EnemyDef(
        name: "Мышь",
        threat: "Обычная мышь. Кусает кота на 5 и даёт 14 сытости.",
        speed: 45,
        radius: 10,
        spriteHalf: 28,
        hits: 1,
        bite: BiteDef(damage: 5, every: 1),
        steal: nil,
        eat: EatDef(hunger: 14, xp: 10),
        poison: nil,
        buff: nil
    )

    /// Быстрый таракан.
    public static let cockroach = EnemyDef(
        name: "Таракан",
        threat: "Быстрый таракан. Кусает часто, но слабо: на 3.",
        speed: 70,
        radius: 12,
        spriteHalf: 32,
        hits: 1,
        bite: BiteDef(damage: 3, every: 0.7),
        steal: nil,
        eat: EatDef(hunger: 8, xp: 8),
        poison: nil,
        buff: nil
    )

    /// Ядовитая мышь: ворует сытость и травит кота.
    public static let poisonMouse = EnemyDef(
        name: "Ядовитая мышь",
        threat: "Воркует сытость и травит кота: 15 урона и вдвое быстрее голод.",
        speed: 36,
        radius: 11,
        spriteHalf: 30,
        hits: 1,
        bite: nil,
        steal: StealDef(hunger: 8, every: 1.5),
        eat: EatDef(hunger: 0, xp: 4),
        poison: PoisonDef(damage: 15, duration: 6),
        buff: nil
    )

    /// Ядовитый таракан: ворует сытость и травит кота.
    public static let poisonCockroach = EnemyDef(
        name: "Ядовитый таракан",
        threat: "Воркует сытость и травит кота: 15 урона и вдвое быстрее голод.",
        speed: 58,
        radius: 13,
        spriteHalf: 32,
        hits: 1,
        bite: nil,
        steal: StealDef(hunger: 6, every: 1),
        eat: EatDef(hunger: 0, xp: 4),
        poison: PoisonDef(damage: 15, duration: 6),
        buff: nil
    )

    /// Мышь-разгон: даёт бафф разгона.
    public static let boostMouse = EnemyDef(
        name: "Мышь-разгон",
        threat: "Даёт разгон: кот на 10 с бросается на 50 % быстрее.",
        speed: 55,
        radius: 11,
        spriteHalf: 30,
        hits: 1,
        bite: BiteDef(damage: 4, every: 1),
        steal: nil,
        eat: EatDef(hunger: 6, xp: 15),
        poison: nil,
        buff: BuffDef(kind: .haste, duration: 10, strength: 1.5)
    )

    /// Таракан-сытость: даёт бафф сытости.
    public static let fullCockroach = EnemyDef(
        name: "Таракан-сытость",
        threat: "Даёт сытость: кот на 10 с не голодает вовсе.",
        speed: 50,
        radius: 13,
        spriteHalf: 32,
        hits: 1,
        bite: BiteDef(damage: 3, every: 1),
        steal: nil,
        eat: EatDef(hunger: 6, xp: 15),
        poison: nil,
        buff: BuffDef(kind: .full, duration: 10, strength: 1)
    )

    /// Золотая мышь: убегает и даёт опыт ×2.
    public static let goldMouse = EnemyDef(
        name: "Золотая мышь",
        threat: "Пробегает комнату насквозь и убегает. Даёт опыт ×2 на 10 с.",
        speed: 75,
        radius: 11,
        spriteHalf: 32,
        hits: 1,
        bite: nil,
        steal: nil,
        eat: EatDef(hunger: 4, xp: 30),
        poison: nil,
        // Дизайн 6.3: бафф «Опыт ×2» — опыт удваивается.
        buff: BuffDef(kind: .doubleXp, duration: 10, strength: 2)
    )

    /// Крыса-босс.
    public static let rat = EnemyDef(
        name: "Крыса",
        threat: "Крыса-босс. Пять попаданий, кусает на 12. Съесть — 50 сытости.",
        speed: 28,
        radius: 24,
        spriteHalf: 54,
        hits: 5,
        bite: BiteDef(damage: 12, every: 1.2),
        steal: nil,
        eat: EatDef(hunger: 50, xp: 0),
        poison: nil,
        buff: nil
    )

    /// Все враги по порядку таблицы.
    public static let all: [EnemyDef] = [
        mouse, cockroach, poisonMouse, poisonCockroach,
        boostMouse, fullCockroach, goldMouse, rat,
    ]

    /// Описание врага по его виду.
    public static func def(_ kind: EnemyKind) -> EnemyDef {
        switch kind {
        case .mouse: return mouse
        case .cockroach: return cockroach
        case .poisonMouse: return poisonMouse
        case .poisonCockroach: return poisonCockroach
        case .boostMouse: return boostMouse
        case .fullCockroach: return fullCockroach
        case .goldMouse: return goldMouse
        case .rat: return rat
        }
    }
}
