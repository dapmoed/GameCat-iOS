/**
 Улучшения между волнами. Раздел дизайна 6.7.

 После волны игра предлагает три случайных улучшения из доступных: улучшения
 по возрасту недоступны, а взятые до максимума не предлагаются снова. У
 каждого улучшения не больше пяти уровней.
 */

import Foundation

/// Сколько улучшений предлагается за волну.
public let OFFER_COUNT: Int = 3

/// Уровень улучшения в партии.
///
/// - Parameters:
///   - state: партия.
///   - id: идентификатор улучшения.
public func upgradeLevel(_ state: GameState, _ id: String) -> Int {
    state.upgrades[id] ?? 0
}

/// Улучшение по идентификатору.
///
/// - Parameter id: идентификатор улучшения.
public func upgradeDef(_ id: String) -> UpgradeDef? {
    UPGRADES.all.first { $0.id == id }
}

/// Доступные улучшения: по возрасту кота и без превышения максимума.
///
/// - Parameter state: партия.
public func availableUpgrades(_ state: GameState) -> [UpgradeDef] {
    let age = STAGE_ORDER.all.firstIndex(of: state.cat.age) ?? 0
    return UPGRADES.all.filter { upgrade in
        let minAge = STAGE_ORDER.all.firstIndex(of: upgrade.minAge) ?? 0
        if minAge > age { return false }
        return upgradeLevel(state, upgrade.id) < upgrade.maxLevel
    }
}

/// Три случайных доступных улучшения.
///
/// - Parameter state: партия.
public func offerUpgrades(_ state: GameState) -> [UpgradeDef] {
    var pool = availableUpgrades(state)
    let rng = gameRng(state)

    var i = pool.count - 1
    while i > 0 {
        let j = rng.int(0, i)
        let swap = pool[i]
        pool[i] = pool[j]
        pool[j] = swap
        i -= 1
    }
    return Array(pool.prefix(OFFER_COUNT))
}

/// Применяет улучшение: поднимает уровень и сразу даёт то, что видно сразу.
///
/// - Parameters:
///   - state: партия.
///   - id: идентификатор улучшения.
public func applyUpgrade(_ state: GameState, _ id: String) {
    guard let def = upgradeDef(id) else { return }

    let level = upgradeLevel(state, id)
    if level >= def.maxLevel { return }
    state.upgrades[id] = level + 1

    let effect = def.effect
    if let healthMax = effect.healthMax, healthMax != 0 {
        state.cat.maxHealth += healthMax
    }
    if let healthNow = effect.healthNow, healthNow != 0 {
        state.cat.health = min(state.cat.maxHealth, state.cat.health + healthNow)
    }
    if let hungerMax = effect.hungerMax, hungerMax != 0 {
        state.cat.maxHunger += hungerMax
    }
    if let hungerNow = effect.hungerNow, hungerNow != 0 {
        state.cat.hunger = min(state.cat.maxHunger, state.cat.hunger + hungerNow)
    }
}

/// Скорость броска: базовая, улучшение «Быстрые лапы» и бафф «Разгон».
///
/// - Parameter state: партия.
public func effectiveLungeSpeed(_ state: GameState) -> Double {
    let paws = upgradeLevel(state, "paws")
    let haste = state.cat.buffs.first { $0.kind == .haste }
    return CAT.lungeSpeed * pow(1.15, Double(paws)) * (haste.map { $0.strength } ?? 1)
}

/// Урон от укуса с учётом улучшения «Толстая шкура».
///
/// - Parameters:
///   - state: партия.
///   - base: базовый урон.
public func effectiveBiteDamage(_ state: GameState, _ base: Double) -> Double {
    base * pow(0.88, Double(upgradeLevel(state, "hide")))
}

/// Урон от яда с учётом улучшения «Крепкий желудок».
///
/// - Parameters:
///   - state: партия.
///   - base: базовый урон.
public func effectivePoisonDamage(_ state: GameState, _ base: Double) -> Double {
    base * pow(0.8, Double(upgradeLevel(state, "gut")))
}

/// Срок отравления с учётом улучшения «Крепкий желудок».
///
/// - Parameters:
///   - state: партия.
///   - base: базовый срок, с.
public func effectivePoisonDuration(_ state: GameState, _ base: Double) -> Double {
    max(0, base - Double(upgradeLevel(state, "gut")))
}

/// Радиус крика с учётом улучшения «Громкий голос».
///
/// - Parameter state: партия.
public func effectiveYellRadius(_ state: GameState) -> Double {
    ABILITIES.yell.radius * pow(1.2, Double(upgradeLevel(state, "voice")))
}

/// Перезарядка крика с учётом улучшения «Громкий голос».
///
/// - Parameter state: партия.
public func effectiveYellCooldown(_ state: GameState) -> Double {
    max(1, ABILITIES.yell.cooldown - Double(upgradeLevel(state, "voice")))
}

/// Перезарядка лазера с учётом улучшения «Лазерный взгляд».
///
/// - Parameter state: партия.
public func effectiveLaserPeriod(_ state: GameState) -> Double {
    max(1, ABILITIES.laser.period - 0.5 * Double(upgradeLevel(state, "laser")))
}

/// Дальность броска клубка с учётом улучшения «Меткость».
///
/// - Parameter state: партия.
public func effectiveBallRange(_ state: GameState) -> Double {
    ABILITIES.ball.maxRange * pow(1.15, Double(upgradeLevel(state, "accuracy")))
}

/// Доля врагов с баффами с учётом улучшения «Удача».
///
/// - Parameter state: партия.
public func effectiveBuffShare(_ state: GameState) -> Double {
    WAVES.buffShare + 0.25 * Double(upgradeLevel(state, "luck"))
}

/// Интервал между подсказками с учётом «Чутья».
///
/// - Parameter state: партия.
public func hintInterval(_ state: GameState) -> Double {
    max(6, 12 - 3 * Double(upgradeLevel(state, "sense")))
}

public enum PermanentUpgrades {
    public static let ids = ["health", "stomach", "paws", "hide", "sense"]

    public static func limit(_ id: String) -> Int {
        ids.contains(id) ? min(3, upgradeDef(id)?.maxLevel ?? 0) : 0
    }
}
