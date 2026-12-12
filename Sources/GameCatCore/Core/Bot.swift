/**
 Бот: три стратегии для прогонов. Раздел дизайна 9.

 «Пассивная» ест ближайшего и не разбирает ядовитых. «Осторожная» ядовитых
 не ест, берёт предметы и пользуется криком. «Человекоподобная» реагирует
 не сразу, промахивается и проверяет декор наугад.
 */
import Foundation

/// Стратегия бота.
public enum BotStrategy: String, CaseIterable, Sendable {
    case passive
    case careful
    case human
}

/// Действие бота за один шаг.
public enum BotAction: Sendable, Equatable {
    /// Враг в очередь броска.
    case target(enemyId: Int)
    /// Вещь, которую бот хочет поднять.
    case item(itemId: Int)
    /// Способность: крик, лазер или бросок клубка.
    case ability(kind: AbilityKind, enemyId: Int?)
    /// Улучшение из предложения.
    case upgrade(id: String)
}

/// Сколько целей бот ставит в очередь за один раз.
public let TARGET_LIMIT: Int = 3

/// Какой сытости не хватает, чтобы бот взял предмет.
private let HUNGRY_AT: Double = 60

/// Сколько врагов на поле считается толпой: тогда бот бьёт клубком.
private let CROWD: Int = 5

/// Сколько врагов на поле заставляют человека схватиться за клубок.
private let HUMAN_CROWD: Int = 2

/// Ниже этого здоровья человек не станет есть ядовитое.
private let POISON_HEALTH: Double = 50

/**
 Решение бота для текущего состояния.
 Возвращает nil, когда делать нечего.
 */
public func botInput(_ state: GameState, _ strategy: BotStrategy = .careful) -> BotAction? {
    let actions = botActions(state, strategy, 1, nil)
    return actions.first
}

/**
 Все решения бота за один раз: очередь целей, предмет и способности.
 Очередь целей заполняется целиком — иначе кот простаивает.
 */
public func botActions(
    _ state: GameState,
    _ strategy: BotStrategy = .careful,
    _ limit: Int = TARGET_LIMIT,
    _ checkedDecor: Set<Int>? = nil
) -> [BotAction] {
    if state.phase == .upgrade {
        let offer = state.roomOffer.compactMap { upgradeDef($0) }
        if offer.isEmpty { return [] }
        guard let choice = chooseUpgrade(offer) else { return [] }
        return [.upgrade(id: choice.id)]
    }
    guard state.phase == .fight || state.phase == .intro else { return [] }

    var actions: [BotAction] = []

    // Клубок: ядовитого — первым, потом обычного, если врагов слишком много.
    let mayBall = strategy == .careful || (strategy == .human && state.enemies.count > HUMAN_CROWD)
    if mayBall && state.projectiles.isEmpty && state.cat.ballCooldown <= 0 && canUseAbility(state, .ball) {
        let inRange = state.enemies.filter { inBallRange(state, $0) }
        // Ядовитого бьём первым: он ближе всего к центру и скоро доедет до кота.
        let poison = nearestByCenterDistance(state, inRange.filter { ENEMIES.def($0.kind).poison != nil })
        let ordinary = nearestByCenterDistance(state, inRange.filter { ENEMIES.def($0.kind).poison == nil })
        let target = poison ?? (state.enemies.count > CROWD ? ordinary : nil)
        if let target {
            actions.append(.ability(kind: .ball, enemyId: target.id))
        }
    }

    // Цели: ближайшие враги, которых ещё нет в очереди.
    for enemy in pickEnemies(state, strategy, limit) {
        actions.append(.target(enemyId: enemy.id))
    }

    // Осторожный пользуется контуром под мышью, человекоподобный пробует вслепую.
    if state.phase == .fight && strategy != .passive {
        let item = nearestItem(state, strategy, checkedDecor)
        let urgentThreat = state.enemies.contains { centerDistance(state, $0) < 160 }
        if let item, !urgentThreat, wantsItem(state, strategy) {
            actions.append(.item(itemId: item.id))
        }
    }

    // Крик: оглушает врагов рядом, чтобы спокойно съесть остальных.
    if strategy != .passive && canUseAbility(state, .yell) {
        let near = state.enemies.contains {
            distance($0.x, $0.y, state.cat.x, state.cat.y) <= ABILITIES.yell.radius
        }
        if near { actions.append(.ability(kind: .yell, enemyId: nil)) }
    }

    return actions
}

/**
 Враги, которых бот берёт в очередь.

 Клубком достают тех, кто дальше 220 px от центра. Тех, кто уже подошёл
 близко, клубком не достать — их приходится съедать. Когда толпа, бот ест
 только близких, а остальных бьёт клубком; когда врагов мало, ест всех.
 */
private func pickEnemies(_ state: GameState, _ strategy: BotStrategy, _ limit: Int) -> [EnemyState] {
    var busy = Set(state.cat.targetQueue)
    if let current = state.cat.currentTarget { busy.insert(current) }

    let free = state.enemies.filter { !busy.contains($0.id) }
    if free.isEmpty { return [] }

    let safe = free.filter { ENEMIES.def($0.kind).poison == nil }
    var pool: [EnemyState]
    switch strategy {
    case .passive:
        pool = free
    case .human:
        // Человекоподобный бот съедает треть ядовитых: готов взять ядовитого,
        // если тот рядом и осталось их немного.
        let poisonTotal = state.wave.composition.filter { ENEMIES.def($0).poison != nil }.count
        let mayEatPoison = state.stats.poisonEatenInWave < poisonTotal / 3
            && state.cat.health > POISON_HEALTH
        pool = mayEatPoison ? free : safe
    case .careful:
        pool = safe
    }
    // Если кроме ядовитых никого не осталось, волна не кончится, пока их не
    // съесть или не убить. Тогда бот берёт ближайшего любого вида.
    if pool.isEmpty { pool = free }

    let close = pool.filter { centerDistance(state, $0) <= ABILITIES.ball.minRange }
    let far = pool.filter { centerDistance(state, $0) > ABILITIES.ball.minRange }
    let chosen = state.cat.hunger < HUNGRY_AT ? close + far : close

    // Сортировка устойчивая: при равных расстояниях порядок не меняется.
    let sorted = chosen.enumerated().sorted { lhs, rhs in
        let left = distance(lhs.element.x, lhs.element.y, state.cat.x, state.cat.y)
        let right = distance(rhs.element.x, rhs.element.y, state.cat.x, state.cat.y)
        if left == right { return lhs.offset < rhs.offset }
        return left < right
    }.map(\.element)
    return Array(sorted.prefix(limit))
}

/// На ощупь бот пропускает вещи, которые уже проверил.
private func nearestItem(
    _ state: GameState,
    _ strategy: BotStrategy,
    _ checkedDecor: Set<Int>?
) -> ItemState? {
    let visible = state.items.filter { item in
        guard let checkedDecor else { return true }
        return !checkedDecor.contains(item.id)
    }
    if visible.isEmpty { return nil }
    var best = visible[0]
    var bestDistance = distance(best.x, best.y, state.cat.x, state.cat.y)
    for item in visible.dropFirst() {
        let current = distance(item.x, item.y, state.cat.x, state.cat.y)
        if current < bestDistance {
            best = item
            bestDistance = current
        }
    }
    return best
}

/// Заметит ли бот предмет: человекоподобный замечает половину.
private func wantsItem(_ state: GameState, _ strategy: BotStrategy) -> Bool {
    if strategy == .careful { return true }
    return gameRng(state).chance(0.5)
}

/// Входит ли враг в дальность броска клубка.
private func inBallRange(_ state: GameState, _ enemy: EnemyState) -> Bool {
    let fromCenter = distance(enemy.x, enemy.y, SCREEN.catX, state.homeY)
    return fromCenter > ABILITIES.ball.minRange && fromCenter <= effectiveBallRange(state)
}

/**
 Длина вектора — как `Math.hypot` в оригинале.

 Формула масштабированная: сначала берётся большая сторона, потом она
 умножается на корень из `1 + (меньшая / большая)²`. Обычный
 `sqrt(x * x + y * y)` отличается от `Math.hypot` на единицу в последнем
 бите примерно в трети случаев, и на такой разнице ломаются сравнения
 «достиг ли кот врага»: кот то бьёт, то зависает в сантиметре от цели.
 */
public func hypot(_ x: Double, _ y: Double) -> Double {
    // В JS бесконечность побеждает NaN: hypot(∞, NaN) — это ∞.
    if x.isNaN || y.isNaN {
        if x.isInfinite || y.isInfinite { return .infinity }
        return .nan
    }
    let a = abs(x)
    let b = abs(y)
    let longer = max(a, b)
    let shorter = min(a, b)
    if longer == 0 { return 0 }
    if longer.isInfinite { return longer }
    let ratio = shorter / longer
    return longer * (1 + ratio * ratio).squareRoot()
}

/// Расстояние между точками.
private func distance(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) -> Double {
    hypot(x1 - x2, y1 - y2)
}

/// Расстояние врага от центра комнаты.
private func centerDistance(_ state: GameState, _ enemy: EnemyState) -> Double {
    distance(enemy.x, enemy.y, SCREEN.catX, state.homeY)
}

/// Ближайший к центру враг: при равных расстояниях первый в списке.
private func nearestByCenterDistance(_ state: GameState, _ enemies: [EnemyState]) -> EnemyState? {
    var best: EnemyState?
    var bestDistance = 0.0
    for enemy in enemies {
        let current = centerDistance(state, enemy)
        if best == nil || current < bestDistance {
            best = enemy
            bestDistance = current
        }
    }
    return best
}

/**
 Порядок, в каком бот берёт улучшения: сначала то, что спасает от урона,
 потом то, что помогает быстрее есть.
 */
private let UPGRADE_PRIORITY = [
    "health",
    "gut",
    "stomach",
    "hide",
    "paws",
    "sense",
    "accuracy",
    "voice",
    "laser",
]

/// Выбор улучшения из предложенных.
private func chooseUpgrade(_ offer: [UpgradeDef]) -> UpgradeDef? {
    for id in UPGRADE_PRIORITY {
        if let found = offer.first(where: { $0.id == id }) { return found }
    }
    return offer.first
}
