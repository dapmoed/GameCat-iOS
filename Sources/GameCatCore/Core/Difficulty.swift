/**
 Сложность партии: множители игровых чисел. Бэклог B3, B4.

 Сложность живёт в состоянии партии (`state.difficulty`). Обычно её выбирают
 до старта, но переключить можно и в паузе — тогда она действует сразу на
 партию, которая идёт. Модуль собирает числа одним местом: правила берут
 множитель отсюда и не знают, откуда он взялся.

 Множители принимают идентификатор сложности, а не состояние: здоровье и
 сытость кота считаются в момент создания партии, когда состояния ещё нет.
 Пересчёт уже идущей партии — отдельная функция `setDifficulty`: там нужна
 и сама партия, и её улучшения.
 */

/// Таблица сложности по идентификатору.
///
/// Неизвестный идентификатор даёт обычную сложность: числа партии не ломаются.
///
/// - Parameter id: идентификатор сложности.
public func difficultyOf(_ id: DifficultyId) -> DifficultyDef {
    DIFFICULTIES.def(id)
}

/// Сколько врагов в волне при этой сложности.
///
/// Число округляется: волна должна состоять из целого числа врагов.
///
/// - Parameters:
///   - id: сложность.
///   - wave: номер волны.
public func difficultyEnemyCount(_ id: DifficultyId, _ wave: Double) -> Int {
    let raw = Double(WAVES.enemyCount(wave)) * difficultyOf(id).enemyCount
    // Math.round в TS — это floor(x + 0.5).
    return max(1, Int((raw + 0.5).rounded(.down)))
}

/// Сколько врагов в волне при этой сложности: номер волны целым числом.
///
/// - Parameters:
///   - id: сложность.
///   - wave: номер волны.
public func difficultyEnemyCount(_ id: DifficultyId, _ wave: Int) -> Int {
    difficultyEnemyCount(id, Double(wave))
}

/// Множитель скорости врагов: волна и сложность вместе.
///
/// - Parameters:
///   - id: сложность.
///   - wave: номер волны.
public func difficultySpeedMultiplier(_ id: DifficultyId, _ wave: Double) -> Double {
    WAVES.speedMultiplier(wave) * difficultyOf(id).enemySpeed
}

/// Множитель скорости врагов: номер волны целым числом.
///
/// - Parameters:
///   - id: сложность.
///   - wave: номер волны.
public func difficultySpeedMultiplier(_ id: DifficultyId, _ wave: Int) -> Double {
    difficultySpeedMultiplier(id, Double(wave))
}

/// Урон от укуса с учётом сложности.
///
/// - Parameters:
///   - id: сложность.
///   - base: базовый урон врага.
public func difficultyBiteDamage(_ id: DifficultyId, _ base: Double) -> Double {
    base * difficultyOf(id).biteDamage
}

/// Запас здоровья кота при этой сложности.
///
/// - Parameters:
///   - id: сложность.
///   - base: базовый запас здоровья.
public func difficultyCatHealth(_ id: DifficultyId, _ base: Double) -> Double {
    // Math.round в TS — это floor(x + 0.5).
    (base * difficultyOf(id).catHealth + 0.5).rounded(.down)
}

/// Запас сытости кота при этой сложности.
///
/// - Parameters:
///   - id: сложность.
///   - base: базовый запас сытости.
public func difficultyCatHunger(_ id: DifficultyId, _ base: Double) -> Double {
    // Math.round в TS — это floor(x + 0.5).
    (base * difficultyOf(id).catHunger + 0.5).rounded(.down)
}

/**
 Меняет сложность партии, которая уже идёт.

 Сложность лежит в состоянии партии, поэтому её можно сменить посреди боя:
 запас кота, урон от укуса и скорость врагов читаются из состояния каждый
 шаг и меняются сразу. Состав волны уже собран, поэтому число врагов и
 предметов меняется со следующей волны.

 - Parameters:
   - state: партия.
   - id: новая сложность.
 */
public func setDifficulty(_ state: GameState, _ id: DifficultyId) {
    if state.difficulty == id { return }

    let oldMaxHealth = state.cat.maxHealth
    let oldMaxHunger = state.cat.maxHunger

    state.mixedDifficulty = true
    let previous = state.lowestDifficulty ?? state.difficulty
    state.lowestDifficulty = Campaign.medals(previous) < Campaign.medals(id) ? previous : id
    state.difficulty = id

    // Запас кота — это база по сложности плюс то, что дали улучшения. Бонусы
    // улучшений уже взяты, поэтому они переносятся как есть.
    state.cat.maxHealth = difficultyCatHealth(id, CAT.maxHealth) + upgradeBonus(state) { $0.healthMax }
    state.cat.maxHunger = difficultyCatHunger(id, CAT.maxHunger) + upgradeBonus(state) { $0.hungerMax }

    // Текущее здоровье и сытость идут вместе с запасом: кот не должен ни
    // получить бесплатное здоровье, ни погибнуть от смены настройки.
    state.cat.health = rescale(state.cat.health, oldMaxHealth, state.cat.maxHealth)
    state.cat.hunger = rescale(state.cat.hunger, oldMaxHunger, state.cat.maxHunger)
}

/// Прибавка к запасу кота от уже взятых улучшений.
///
/// - Parameters:
///   - state: партия.
///   - effect: какое число эффекта улучшения считаем: запас здоровья или
///     запас сытости.
private func upgradeBonus(_ state: GameState, _ effect: (UpgradeEffect) -> Double?) -> Double {
    var bonus: Double = 0
    for upgrade in UPGRADES.all {
        guard let perLevel = effect(upgrade.effect), perLevel != 0 else { continue }
        bonus += perLevel * Double(state.upgrades[upgrade.id] ?? 0)
    }
    return bonus
}

/// Пересчитывает текущее значение под новый запас.
///
/// Доля остаётся прежней, значение — в границах нового запаса.
///
/// - Parameters:
///   - value: текущее значение.
///   - oldMax: старый запас.
///   - newMax: новый запас.
private func rescale(_ value: Double, _ oldMax: Double, _ newMax: Double) -> Double {
    if oldMax <= 0 { return max(0, min(value, newMax)) }
    let scaled = (value / oldMax) * newMax
    // Math.round в TS — это floor(x + 0.5).
    return (max(0, min(newMax, scaled)) + 0.5).rounded(.down)
}
