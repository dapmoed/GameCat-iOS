/// Характеристики кота. Раздел дизайна 6.2, 6.1, 6.3, 6.6.

/// Возраст кота.
public enum CatAge: String, CaseIterable, Sendable, Codable {
    case kitten
    case teen
    case adult
    case senior
}

/// Стадии кота по порядку получения.
public enum STAGE_ORDER {
    /// Все стадии по порядку: котёнок, подросток, взрослый, пожилой.
    public static let all: [CatAge] = [.kitten, .teen, .adult, .senior]
}

/// Пороги опыта для смены возраста.
///
/// Подобраны прогоном бота (отчёт этапа 1): котёнок сменяется подростком
/// примерно на волне 4–5, взрослым — на девятой, пожилым — на тринадцатой.
public struct XpThresholds: Sendable {
    /// Порог опыта для подростка.
    public let teen: Double
    /// Порог опыта для взрослого.
    public let adult: Double
    /// Порог опыта для пожилого.
    public let senior: Double

    public init(teen: Double, adult: Double, senior: Double) {
        self.teen = teen
        self.adult = adult
        self.senior = senior
    }
}

/// Числа кота.
public enum CAT {
    /// Запас здоровья.
    public static let maxHealth: Double = 100
    /// Запас сытости.
    public static let maxHunger: Double = 100
    /// Скорость падения сытости, в секунду.
    public static let hungerDrain: Double = 1.4
    /// Урон от голода при сытости 0, в секунду.
    public static let starveDamage: Double = 4
    /// Скорость броска к цели, px/с.
    public static let lungeSpeed: Double = 700
    /// Скорость возвращения в центр, px/с.
    public static let returnSpeed: Double = 900
    /// Время на укус, с.
    public static let biteTime: Double = 0.18
    /// Максимальная длительность броска, с.
    public static let lungeMaxTime: Double = 1.5
    /// Сколько целей стоит в очереди бросков.
    public static let queueSize: Int = 3
    /// Минимальная пауза между действиями врага у кота, с.
    public static let minActionDelay: Double = 0.4
    /// Сколько здоровья кот получает при смене возраста.
    public static let stageHeal: Double = 30
    /// Во сколько раз падает сытость при отравлении.
    public static let poisonHungerMultiplier: Double = 2
    /// Пороги опыта для смены возраста.
    public static let xpThresholds = XpThresholds(teen: 450, adult: 1550, senior: 2700)
}
