/**
 Параметры способностей кота. Раздел дизайна 6.6.

 Способности накапливаются: у подростка появляется бросок клубка, у взрослого
 — крик, у пожилого — глаза-лазеры.
 */

/// Виды способностей.
public enum AbilityKind: String, CaseIterable, Sendable, Codable {
    case ball
    case yell
    case laser
}

/// Все способности по порядку получения.
public enum ABILITY_KINDS {
    /// Способности по порядку получения.
    public static let all: [AbilityKind] = [.ball, .yell, .laser]
}

/// С какого возраста доступна способность.
public enum ABILITY_AGE {
    /// Возраст, с которого способность доступна.
    public static let byKind: [AbilityKind: CatAge] = [
        .ball: .teen,
        .yell: .adult,
        .laser: .senior,
    ]
}

/// Бросок клубка.
public struct BallAbility: Sendable {
    /// Ближе этого расстояния клубок не бросается.
    public let minRange: Double
    /// Дальше этого расстояния клубок не бросается.
    public let maxRange: Double
    /// Скорость снаряда.
    public let speed: Double
    /// Перезарядка клубка, с.
    public let cooldown: Double

    public init(minRange: Double, maxRange: Double, speed: Double, cooldown: Double) {
        self.minRange = minRange
        self.maxRange = maxRange
        self.speed = speed
        self.cooldown = cooldown
    }
}

/// Крик.
public struct YellAbility: Sendable {
    /// Радиус крика, px.
    public let radius: Double
    /// Сколько секунд враг лежит на спине.
    public let stunTime: Double
    /// Перезарядка крика, с.
    public let cooldown: Double

    public init(radius: Double, stunTime: Double, cooldown: Double) {
        self.radius = radius
        self.stunTime = stunTime
        self.cooldown = cooldown
    }
}

/// Лазерный взгляд.
public struct LaserAbility: Sendable {
    /// Как часто лазер выжигает врага.
    public let period: Double

    public init(period: Double) {
        self.period = period
    }
}

/// Параметры способностей кота.
public enum ABILITIES {
    /// Бросок клубка: дальность от центра, px, и скорость снаряда, px/с.
    public static let ball = BallAbility(minRange: 220, maxRange: 420, speed: 900, cooldown: 5)
    /// Крик: радиус, время оглушения и перезарядка.
    public static let yell = YellAbility(radius: 170, stunTime: 3, cooldown: 12)
    /// Лазерный взгляд: период срабатывания, с.
    public static let laser = LaserAbility(period: 5)
}
