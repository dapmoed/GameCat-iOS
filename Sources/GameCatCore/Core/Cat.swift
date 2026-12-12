/**
 Кот: здоровье, сытость, голодание. Раздел дизайна 6.2.

 Два источника урона по дизайну: враг у кота кусает, а при пустой сытости
 кот голодает. Отравление временно ускоряет падение сытости.
 */

/// Добавляет здоровье, не выше запаса.
///
/// - Parameters:
///   - state: партия.
///   - amount: сколько здоровья добавить.
public func healCat(_ state: GameState, _ amount: Double) {
    state.cat.health = min(state.cat.maxHealth, state.cat.health + amount)
}

/// Добавляет сытость, не выше запаса.
///
/// - Parameters:
///   - state: партия.
///   - amount: сколько сытости добавить.
public func feedCat(_ state: GameState, _ amount: Double) {
    state.cat.hunger = max(0, min(state.cat.maxHunger, state.cat.hunger + amount))
}

/// Наносит урон: здоровье не падает ниже нуля.
///
/// - Parameters:
///   - state: партия.
///   - amount: сколько здоровья снять.
public func damageCat(_ state: GameState, _ amount: Double, source: DeathCause = .bites) {
    guard amount > 0, !isDead(state) else { return }
    state.damageSource = source
    state.cat.health = max(0, state.cat.health - amount)
    state.stats.damageTaken += amount
    if isDead(state) { state.stats.deathCause = source }
}

/// Кот жив, пока есть здоровье.
///
/// - Parameter state: партия.
public func isDead(_ state: GameState) -> Bool {
    state.cat.health <= 0
}

/// Действует ли отравление в этот момент.
///
/// - Parameter state: партия.
public func isPoisoned(_ state: GameState) -> Bool {
    state.time < state.cat.poisonUntil
}

/**
 От чего кот погиб: голод, яд или укусы.

 Для старых снимков без источника используется состояние кота: пустая сытость —
 голод, действующее отравление — яд, иначе укусы. Порядок тот же, что и в
 отчёте прогона, поэтому бот и игра называют одну и ту же причину.

 - Parameter state: партия.
 */
public func deathCause(_ state: GameState) -> DeathCause {
    if let cause = state.stats.deathCause { return cause }
    if state.cat.hunger <= 0 { return .hunger }
    if isPoisoned(state) { return .poison }
    return .bites
}

/**
 Обновляет здоровье и сытость за шаг.

 Сытость падает на `CAT.hungerDrain` в секунду, при отравлении — вдвое
 быстрее. При пустой сытости кот теряет `CAT.starveDamage` в секунду.

 - Parameters:
   - state: партия.
   - dt: шаг времени, с.
 */
public func updateCat(_ state: GameState, _ dt: Double) {
    let drain = hungerDrain(state)
    state.cat.hunger = max(0, state.cat.hunger - drain * dt)

    if state.cat.hunger <= 0 {
        damageCat(state, CAT.starveDamage * dt, source: .hunger)
    }
}
