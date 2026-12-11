/**
 Очки партии: веса и подписи. Бэклог B2, раздел дизайна 6.8.

 Все числа очков лежат здесь, чтобы их можно было крутить, не трогая правила.
 Очки считаются в ядре (`src/core/score.ts`) из состояния партии: одна и та же
 партия с одним зерном всегда даёт один и тот же итог.

 Счёт виден и в бою: он стоит в шкалах справа в ряду комнаты и возраста. В
 счёт боя не входят бонусы за здоровье и сытость — их начисляют в конце
 партии, поэтому число только растёт.
 */

/// Вес съеденного врага: за что его считают.
public enum EnemyTier: String, CaseIterable, Sendable, Codable {
    case normal
    case gold
    case poison
    case boss
}

/// От чего кот погиб.
public enum DeathCause: String, CaseIterable, Sendable, Codable {
    case hunger = "голод"
    case poison = "яд"
    case bites = "укусы"
}

/// Очки за убранного врага по весу.
public struct EnemyScore: Sendable {
    /// Обычный съедобный враг.
    public let normal: Double
    /// Золотая мышь.
    public let gold: Double
    /// Ядовитый враг.
    public let poison: Double
    /// Крыса-босс.
    public let boss: Double

    public init(normal: Double, gold: Double, poison: Double, boss: Double) {
        self.normal = normal
        self.gold = gold
        self.poison = poison
        self.boss = boss
    }
}

/// Скорость уборки врага: полный вес до `fast` с, ноль после `slow` с.
public struct SpeedScore: Sendable {
    /// Время полного веса, с.
    public let fast: Double
    /// Время нулевого веса, с.
    public let slow: Double

    public init(fast: Double, slow: Double) {
        self.fast = fast
        self.slow = slow
    }
}

/**
 Веса очков.

 `enemy` — очки за убранного врага по весу: золотая мышь стоит дороже
 обычной, ядовитая — дороже обычной, но меньше золотой, крыса-босс — дороже
 всех. `item` — за предмет, `wave` — за пройденную волну. `health` и
 `hunger` — за каждый оставшийся единицу здоровья и сытости в конце
 партии. `poisonPenalty` — штраф за смерть от яда.

 `speed` — как быстро врага нужно убрать, чтобы получить полный вес.
 `fast` секунд — полный вес, `slow` секунд — ноль; между ними вес убывает
 линейно. Время считается от появления врага на поле до его убирания.
 */
public enum SCORE {
    /// Очки за убранного врага по весу.
    public static let enemy = EnemyScore(normal: 10, gold: 40, poison: 15, boss: 100)
    /// Очки за собранный предмет.
    public static let item: Double = 50
    /// Очки за пройденную волну.
    public static let wave: Double = 100
    /// Очки за каждую оставшуюся единицу здоровья.
    public static let health: Double = 2
    /// Очки за каждую оставшуюся единицу сытости.
    public static let hunger: Double = 1
    /// Штраф за смерть от яда.
    public static let poisonPenalty: Double = 150
    /// Скорость уборки врага: полный вес до `fast` с, ноль после `slow` с.
    public static let speed = SpeedScore(fast: 3, slow: 12)
    /// Вес каждого вида врага.
    public static let enemyTier: [EnemyKind: EnemyTier] = [
        .mouse: .normal,
        .cockroach: .normal,
        .boostMouse: .normal,
        .fullCockroach: .normal,
        .goldMouse: .gold,
        .poisonMouse: .poison,
        .poisonCockroach: .poison,
        .rat: .boss,
    ]
}

/// Подписи составляющих итога.
public enum SCORE_LABELS {
    /// Очки за врагов.
    public static let enemies: String = "враги"
    /// Очки за предметы.
    public static let items: String = "предметы"
    /// Очки за волны.
    public static let waves: String = "комнаты"
    /// Бонусы за состояние кота.
    public static let bonus: String = "бонусы"
    /// Штраф за смерть от яда.
    public static let penalty: String = "штраф за яд"
}
