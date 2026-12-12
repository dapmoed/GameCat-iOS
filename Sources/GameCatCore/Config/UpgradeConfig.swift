/** Улучшения между волнами. Раздел дизайна 6.7. */

/**
 Числа эффекта за один уровень улучшения.

 Множители применяются на уровень: «Быстрые лапы» дают 1,15 за уровень,
 «Толстая шкура» — 0,88 от урона. Остальные числа — прибавки.
 */
public struct UpgradeEffect: Sendable {
    /// Прибавка к запасу здоровья.
    public let healthMax: Double?
    /// Прибавка к текущему здоровью.
    public let healthNow: Double?
    /// Прибавка к запасу сытости.
    public let hungerMax: Double?
    /// Прибавка к текущей сытости.
    public let hungerNow: Double?
    /// Множитель скорости броска за уровень.
    public let lungeSpeedMul: Double?
    /// Множитель урона от укусов за уровень.
    public let biteDamageMul: Double?
    /// Множитель урона от яда за уровень.
    public let poisonDamageMul: Double?
    /// Отнимаемое время отравления за уровень, с.
    public let poisonDuration: Double?
    /// Сокращение интервала подсказки в секундах.
    public let hintIntervalReduction: Double?
    /// Прибавка к доле врагов с баффами за уровень.
    public let buffShare: Double?
    /// Множитель дальности броска клубка за уровень.
    public let ballRangeMul: Double?
    /// Множитель радиуса крика за уровень.
    public let yellRadiusMul: Double?
    /// Отнимаемая перезарядка крика за уровень, с.
    public let yellCooldown: Double?
    /// Отнимаемая перезарядка лазера за уровень, с.
    public let laserPeriod: Double?

    public init(
        healthMax: Double? = nil,
        healthNow: Double? = nil,
        hungerMax: Double? = nil,
        hungerNow: Double? = nil,
        lungeSpeedMul: Double? = nil,
        biteDamageMul: Double? = nil,
        poisonDamageMul: Double? = nil,
        poisonDuration: Double? = nil,
        hintIntervalReduction: Double? = nil,
        buffShare: Double? = nil,
        ballRangeMul: Double? = nil,
        yellRadiusMul: Double? = nil,
        yellCooldown: Double? = nil,
        laserPeriod: Double? = nil
    ) {
        self.healthMax = healthMax
        self.healthNow = healthNow
        self.hungerMax = hungerMax
        self.hungerNow = hungerNow
        self.lungeSpeedMul = lungeSpeedMul
        self.biteDamageMul = biteDamageMul
        self.poisonDamageMul = poisonDamageMul
        self.poisonDuration = poisonDuration
        self.hintIntervalReduction = hintIntervalReduction
        self.buffShare = buffShare
        self.ballRangeMul = ballRangeMul
        self.yellRadiusMul = yellRadiusMul
        self.yellCooldown = yellCooldown
        self.laserPeriod = laserPeriod
    }
}

/// Улучшение между волнами.
public struct UpgradeDef: Sendable {
    /// Идентификатор улучшения.
    public let id: String
    /// Название для интерфейса.
    public let name: String
    /// Эффект за уровень.
    public let description: String
    /// Максимальный уровень.
    public let maxLevel: Int
    /// С какого возраста улучшение доступно.
    public let minAge: CatAge
    /// Числа эффекта за уровень.
    public let effect: UpgradeEffect

    public init(
        id: String,
        name: String,
        description: String,
        maxLevel: Int,
        minAge: CatAge,
        effect: UpgradeEffect
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.maxLevel = maxLevel
        self.minAge = minAge
        self.effect = effect
    }
}

/// Улучшения между волнами.
public enum UPGRADES {
    /// Все улучшения по порядку таблицы.
    public static let all: [UpgradeDef] = [
        UpgradeDef(
            id: "health",
            name: "Крепкое здоровье",
            description: "+20 к запасу здоровья и +20 здоровья сразу",
            maxLevel: 5,
            minAge: .kitten,
            effect: UpgradeEffect(healthMax: 20, healthNow: 20)
        ),
        UpgradeDef(
            id: "stomach",
            name: "Большой желудок",
            description: "+20 к запасу сытости и +20 сытости сразу",
            maxLevel: 5,
            minAge: .kitten,
            effect: UpgradeEffect(hungerMax: 20, hungerNow: 20)
        ),
        UpgradeDef(
            id: "paws",
            name: "Быстрые лапы",
            description: "скорость броска +15 %",
            maxLevel: 5,
            minAge: .kitten,
            effect: UpgradeEffect(lungeSpeedMul: 1.15)
        ),
        UpgradeDef(
            id: "hide",
            name: "Толстая шкура",
            description: "урон от укусов −12 %",
            maxLevel: 5,
            minAge: .kitten,
            effect: UpgradeEffect(biteDamageMul: 0.88)
        ),
        UpgradeDef(
            id: "gut",
            name: "Крепкий желудок",
            description: "урон от яда −20 %, отравление короче на 1 с",
            maxLevel: 5,
            minAge: .kitten,
            effect: UpgradeEffect(poisonDamageMul: 0.8, poisonDuration: -1)
        ),
        UpgradeDef(
            id: "sense",
            name: "Чутьё",
            description: "подсказка появляется на 3 с раньше (минимум 6 с)",
            maxLevel: 2,
            minAge: .kitten,
            effect: UpgradeEffect(hintIntervalReduction: 3)
        ),
        UpgradeDef(
            id: "luck",
            name: "Удача",
            description: "шанс появления врагов с баффами +25 %",
            maxLevel: 5,
            minAge: .kitten,
            effect: UpgradeEffect(buffShare: 0.25)
        ),
        UpgradeDef(
            id: "accuracy",
            name: "Меткость",
            description: "дальность броска клубка +15 %",
            maxLevel: 5,
            minAge: .teen,
            effect: UpgradeEffect(ballRangeMul: 1.15)
        ),
        UpgradeDef(
            id: "voice",
            name: "Громкий голос",
            description: "радиус крика +20 %, перезарядка −1 с",
            maxLevel: 5,
            minAge: .adult,
            effect: UpgradeEffect(yellRadiusMul: 1.2, yellCooldown: -1)
        ),
        UpgradeDef(
            id: "laser",
            name: "Лазерный взгляд",
            description: "перезарядка лазера −0,5 с",
            maxLevel: 5,
            minAge: .senior,
            effect: UpgradeEffect(laserPeriod: -0.5)
        ),
    ]
}
