/**
 Очки партии: считаются из состояния, а не из событий экрана. Бэклог B2.

 Итог детерминирован: одна и та же партия с одним зерном всегда даёт один и
 тот же результат. Итог равен сумме составляющих — разбивка на экране
 показывает ровно то, из чего сложился счёт.

 Составляющие:
   - враги: убранные враги с весом по виду (`SCORE.enemy`), умноженным на
     долю за скорость уборки;
   - предметы: собранные предметы (`SCORE.item`);
   - волны: пройденные волны (`SCORE.wave`);
   - бонусы: оставшееся здоровье и сытость в конце партии;
   - штраф: за смерть от яда.
 */

/// Разбивка очков по составляющим.
public struct ScoreBreakdown: Sendable {
    /// Очки за врагов.
    public var enemies: Double
    /// Очки за предметы.
    public var items: Double
    /// Очки за волны.
    public var waves: Double
    /// Бонусы за состояние кота.
    public var bonus: Double
    /// Штраф за смерть от яда: отрицательное число.
    public var penalty: Double
    /// Итог: сумма составляющих.
    public var total: Double

    public init(
        enemies: Double,
        items: Double,
        waves: Double,
        bonus: Double,
        penalty: Double,
        total: Double
    ) {
        self.enemies = enemies
        self.items = items
        self.waves = waves
        self.bonus = bonus
        self.penalty = penalty
        self.total = total
    }
}

/// Считает очки партии по её состоянию.
///
/// - Parameter state: партия.
public func scoreBreakdown(_ state: GameState) -> ScoreBreakdown {
    let stats = state.stats

    // Очки за врагов уже посчитаны при их уборке: там известно, как быстро
    // игрок их убрал.
    let enemies = stats.enemyScore

    let items = Double(stats.itemsUsed) * SCORE.item
    let waves = Double(stats.wavesCleared) * SCORE.wave

    // Бонус за состояние кота: столько очков, сколько у него осталось здоровья
    // и сытости. Кот, погибший от голода, здоровья не имеет — бонус за него 0.
    // Math.round в TS — это floor(x + 0.5).
    let bonus = max(0, (state.cat.health + 0.5).rounded(.down)) * SCORE.health
        + max(0, (state.cat.hunger + 0.5).rounded(.down)) * SCORE.hunger

    // Штраф за яд вычитается из итога: смерть от отравления стоит очков.
    let penalty = stats.deathCause == .poison ? -SCORE.poisonPenalty : 0

    return ScoreBreakdown(
        enemies: enemies,
        items: items,
        waves: waves,
        bonus: bonus,
        penalty: penalty,
        total: enemies + items + waves + bonus + penalty
    )
}

/// Счёт, набранный к текущему моменту партии.
///
/// Это то, что показывается в бою. Бонусы за здоровье и сытость в него не
/// входят: они считаются в конце партии, а в бою счёт должен только расти.
/// Штраф за яд тоже ждёт конца партии — пока кот жив, его нет.
///
/// - Parameter state: партия.
public func liveScore(_ state: GameState) -> Double {
    let breakdown = scoreBreakdown(state)
    return breakdown.enemies + breakdown.items + breakdown.waves
}

/// Доля веса врага по времени его жизни.
///
/// Враг, убранный быстро, стоит полного веса; враг, проживший на поле долго, —
/// почти ничего: вес убывает линейно и доходит до нуля.
///
/// - Parameter age: сколько секунд враг пробыл на поле, с.
public func speedFactor(_ age: Double) -> Double {
    let fast = SCORE.speed.fast
    let slow = SCORE.speed.slow
    if !age.isFinite || age <= fast { return 1 }
    if age >= slow { return 0 }
    return 1 - (age - fast) / (slow - fast)
}

/// Очки за убранного врага.
///
/// Вес врага по виду, умноженный на долю за скорость уборки. Считается в тот
/// момент, когда враг убран: только там известно, сколько он пробыл на поле.
///
/// - Parameters:
///   - state: партия.
///   - enemy: убранный враг.
public func enemyScore(_ state: GameState, _ enemy: EnemyState) -> Double {
    let tier = SCORE.enemyTier[enemy.kind] ?? .normal
    let weight = enemyWeight(tier)
    // Враг, у которого нет времени появления, считается только что появившимся:
    // так счёт не ломается на врагах, поставленных мимо ядра.
    let appearedAt = enemy.appearedAt.isFinite ? enemy.appearedAt : state.time
    let age = max(0, state.time - appearedAt)
    // Math.round в TS — это floor(x + 0.5).
    return (weight * speedFactor(age) + 0.5).rounded(.down)
}

/// Вес очков врага по его виду-весу.
///
/// - Parameter tier: вес вида врага.
private func enemyWeight(_ tier: EnemyTier) -> Double {
    switch tier {
    case .normal: return SCORE.enemy.normal
    case .gold: return SCORE.enemy.gold
    case .poison: return SCORE.enemy.poison
    case .boss: return SCORE.enemy.boss
    }
}
