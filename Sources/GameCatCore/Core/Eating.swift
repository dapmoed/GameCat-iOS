/**
 Съедание врага: сытость, опыт, яд и баффы. Раздел дизайна 6.3.

 Ядовитый враг при съедании отравляет: урон сразу и на `poison.duration`
 секунд сытость падает вдвое быстрее. Отравление не копится: новое
 отравление обновляет срок, а не складывает его.
 */

/// Съедает врага: сытость, опыт, яд и бафф.
///
/// - Parameters:
///   - state: партия.
///   - enemy: съеденный враг.
public func eatEnemy(_ state: GameState, _ enemy: EnemyState) {
    let def = ENEMIES.def(enemy.kind)

    feedCat(state, def.eat.hunger)
    state.cat.xp += xpGain(state, def.eat.xp)

    // Съеденные враги считаются по виду: у каждого вида свой вес в очках.
    let tier = SCORE.enemyTier[enemy.kind] ?? .normal
    switch tier {
    case .gold: state.stats.eatenGold += 1
    case .poison: state.stats.eatenPoison += 1
    case .boss: state.stats.eatenBoss += 1
    case .normal: state.stats.eatenNormal += 1
    }

    if let poison = def.poison {
        state.stats.poisonEaten += 1
        state.stats.poisonEatenInWave += 1
        damageCat(state, effectivePoisonDamage(state, poison.damage), source: .poison)
        // Яд обновляет срок: отравление не накапливается.
        state.cat.poisonUntil = max(
            state.cat.poisonUntil,
            state.time + effectivePoisonDuration(state, poison.duration)
        )
    }

    if let buff = def.buff {
        addBuff(
            state,
            BuffState(
                kind: buff.kind,
                strength: buff.strength,
                until: state.time + buff.duration
            )
        )
    }
}

/// Опыт с учётом баффа «Опыт ×2».
///
/// - Parameters:
///   - state: партия.
///   - base: базовый опыт.
public func xpGain(_ state: GameState, _ base: Double) -> Double {
    guard let buff = activeBuffs(state).first(where: { $0.kind == .doubleXp }) else { return base }
    // Math.round в TS — это floor(x + 0.5).
    return (base * buff.strength + 0.5).rounded(.down)
}

/// Действующие баффы: просроченные отбрасываются.
///
/// - Parameter state: партия.
public func activeBuffs(_ state: GameState) -> [BuffState] {
    state.cat.buffs = state.cat.buffs.filter { buff in buff.until > state.time }
    return state.cat.buffs
}

/// Есть ли действующий бафф такого вида.
///
/// - Parameters:
///   - state: партия.
///   - kind: вид баффа.
public func hasBuff(_ state: GameState, _ kind: BuffKind) -> Bool {
    activeBuffs(state).contains { buff in buff.kind == kind }
}

/// Добавляет бафф: такой же вид обновляет срок и силу.
///
/// - Parameters:
///   - state: партия.
///   - buff: добавляемый бафф.
public func addBuff(_ state: GameState, _ buff: BuffState) {
    if let existing = state.cat.buffs.first(where: { $0.kind == buff.kind }) {
        existing.until = max(existing.until, buff.until)
        existing.strength = max(existing.strength, buff.strength)
        return
    }
    state.cat.buffs.append(buff)
}

/// Сытость не падает, пока действует бафф «Сытость».
///
/// - Parameter state: партия.
public func isFullBuffed(_ state: GameState) -> Bool {
    hasBuff(state, .full)
}

/// Скорость падения сытости с учётом отравления.
///
/// - Parameter state: партия.
public func hungerDrain(_ state: GameState) -> Double {
    if isFullBuffed(state) { return 0 }
    return CAT.hungerDrain * (state.time < state.cat.poisonUntil ? CAT.poisonHungerMultiplier : 1)
}
