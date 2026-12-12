/**
 Способности кота: возраст, клубок, крик и лазер. Раздел дизайна 6.6.

 Опыт копится и не тратится. Когда он пересекает порог, кот взрослеет,
 лечится на `CAT.stageHeal` и получает новую способность; способности
 накапливаются. Способности наносят урон, но не кормят кота: клубком и
 лазером врага не съесть.
 */

/** Допуск таймеров, с: время накапливается шагами, и остаток может быть ненулевым. */
private let timerEps: Double = 1e-9

/** Насколько близко снаряд должен подойти к врагу, чтобы попасть, px. */
private let ballReach: Double = 6

/** Запас за краем экрана, после которого снаряд пропадает, px. */
private let projectileMargin: Double = 60

/// Возраст кота по накопленному опыту.
public func ageForXp(_ xp: Double) -> CatAge {
    if xp >= CAT.xpThresholds.senior { return .senior }
    if xp >= CAT.xpThresholds.adult { return .adult }
    if xp >= CAT.xpThresholds.teen { return .teen }
    return .kitten
}

/// Номер возраста в порядке взросления.
public func stageIndex(_ state: GameState) -> Int {
    STAGE_ORDER.all.firstIndex(of: state.cat.age) ?? 0
}

/// С какого возраста доступна способность.
public func abilityAge(_ kind: AbilityKind) -> CatAge {
    ABILITY_AGE.byKind[kind] ?? .kitten
}

/// Доступна ли способность по возрасту кота.
public func hasAbility(_ state: GameState, _ kind: AbilityKind) -> Bool {
    let needed = STAGE_ORDER.all.firstIndex(of: abilityAge(kind)) ?? 0
    return stageIndex(state) >= needed
}

/// Можно ли применить способность сейчас: есть возраст и нет перезарядки.
public func canUseAbility(_ state: GameState, _ kind: AbilityKind) -> Bool {
    if state.phase != .fight || !hasAbility(state, kind) { return false }
    switch kind {
    case .yell: return state.cat.yellCooldown <= timerEps
    case .laser: return state.cat.laserCooldown <= timerEps
    case .ball: return state.projectiles.isEmpty && state.cat.ballCooldown <= timerEps
    }
}

/**
 Обновляет возраст кота по опыту. При смене возраста кот лечится на
 `CAT.stageHeal` и получает новую способность.
 */
public func updateAge(_ state: GameState) {
    let age = ageForXp(state.cat.xp)
    if age == state.cat.age { return }
    state.cat.age = age
    healCat(state, CAT.stageHeal)
    // Лазер только что появился: он готов сразу, а дальше — раз в период.
}

/**
 Кричит: враги в радиусе падают на спину и не действуют.
 Возвращает false, если кот ещё не взрослый или крик перезаряжается.
 */
public func useYell(_ state: GameState) -> Bool {
    if !canUseAbility(state, .yell) { return false }
    state.cat.yellCooldown = effectiveYellCooldown(state)

    let radius = effectiveYellRadius(state)
    for enemy in state.enemies {
        if distance(enemy.x, enemy.y, state.cat.x, state.cat.y) <= radius {
            enemy.stunUntil = max(enemy.stunUntil, state.time + ABILITIES.yell.stunTime)
        }
    }
    return true
}

/**
 Кидает клубок в цель. Клубок летит по прямой к цели и наносит одно
 попадание, не давая сытости, яда и опыта. Бросается только по цели,
 которая дальше 220 px и не дальше 420 px от центра комнаты.
 */
public func canThrow(_ state: GameState, at enemy: EnemyState) -> Bool {
    guard canUseAbility(state, .ball) else { return false }
    let distance = jsHypot(enemy.x - SCREEN.catX, enemy.y - SCREEN.catY)
    return distance > ABILITIES.ball.minRange && distance <= effectiveBallRange(state)
}

public func useBall(_ state: GameState, _ enemyId: Int) -> Bool {
    guard let enemy = state.enemies.first(where: { $0.id == enemyId }),
          canThrow(state, at: enemy) else { return false }
    let dx = enemy.x - state.cat.x
    let dy = enemy.y - state.cat.y
    let length = jsHypot(dx, dy)
    let lengthSafe = length > 0 ? length : 1
    let projectile = ProjectileState(
        id: state.nextProjectileId,
        x: state.cat.x,
        y: state.cat.y,
        dirX: dx / lengthSafe,
        dirY: dy / lengthSafe,
        targetId: enemyId
    )
    state.nextProjectileId += 1
    state.projectiles.append(projectile)
    state.cat.ballCooldown = ABILITIES.ball.cooldown
    return true
}

/**
 Выжигает врага лазером: ближайшего ядовитого, а если ядовитых нет —
 самого быстрого. Возвращает false, если лазер перезаряжается или врагов нет.
 */
public func useLaser(_ state: GameState) -> Bool {
    if !hasAbility(state, .laser) { return false }
    if state.cat.laserCooldown > timerEps { return false }

    guard let target = laserTarget(state) else { return false }

    damageWithoutEating(state, target, .laser)
    state.cat.laserCooldown = effectiveLaserPeriod(state)
    state.cat.laserTarget = Vec(x: target.x, y: target.y)
    return true
}

/**
 Обновляет способности: перезарядки, полёт снарядов и автоматический
 выстрел лазера, когда пожилой кот накопил силу.
 */
public func updateAbilities(_ state: GameState, _ dt: Double) {
    let cat = state.cat
    if cat.yellCooldown > 0 { cat.yellCooldown = max(0, cat.yellCooldown - dt) }
    if cat.laserCooldown > 0 { cat.laserCooldown = max(0, cat.laserCooldown - dt) }
    if cat.ballCooldown > 0 { cat.ballCooldown = max(0, cat.ballCooldown - dt) }

    updateProjectiles(state, dt)

    if hasAbility(state, .laser) && cat.laserCooldown <= timerEps {
        _ = useLaser(state)
    }
}

/// Снаряды летят к цели и попадают по ней.
private func updateProjectiles(_ state: GameState, _ dt: Double) {
    let travel = ABILITIES.ball.speed * dt
    var survivors: [ProjectileState] = []

    for projectile in state.projectiles {
        let target = projectile.targetId.flatMap { id in state.enemies.first { $0.id == id } }

        if let target {
            let dx = target.x - projectile.x
            let dy = target.y - projectile.y
            let length = jsHypot(dx, dy)
            let lengthSafe = length > 0 ? length : 1
            projectile.dirX = dx / lengthSafe
            projectile.dirY = dy / lengthSafe
            let reach = ENEMIES.def(target.kind).radius + ballReach
            if length <= reach + travel {
                damageWithoutEating(state, target, .ball)
                continue
            }
        }

        projectile.x += projectile.dirX * travel
        projectile.y += projectile.dirY * travel

        let gone = projectile.x < -projectileMargin
            || projectile.x > SCREEN.width + projectileMargin
            || projectile.y < -projectileMargin
            || projectile.y > SCREEN.height + projectileMargin
        if gone { continue }

        survivors.append(projectile)
    }

    state.projectiles = survivors
}

/// Цель лазера: ближайший ядовитый враг, иначе самый быстрый.
private func laserTarget(_ state: GameState) -> EnemyState? {
    let poison = state.enemies.filter { ENEMIES.def($0.kind).poison != nil }
    if !poison.isEmpty {
        var nearest = poison[0]
        for enemy in poison.dropFirst() {
            if distance(enemy.x, enemy.y, state.cat.x, state.cat.y)
                < distance(nearest.x, nearest.y, state.cat.x, state.cat.y) {
                nearest = enemy
            }
        }
        return nearest
    }
    if state.enemies.isEmpty { return nil }

    var fastest = state.enemies[0]
    for enemy in state.enemies {
        if ENEMIES.def(enemy.kind).speed > ENEMIES.def(fastest.kind).speed { fastest = enemy }
    }
    return fastest
}

/// Одно попадание без съедения: клубок и лазер не дают сытости, яда и опыта.
private func damageWithoutEating(_ state: GameState, _ enemy: EnemyState, _ method: HitMethod) {
    enemy.hp -= 1
    state.register(enemy, method: method)
    if enemy.hp <= 0 { killEnemy(state, enemy) }
}

/// Расстояние между точками.
private func distance(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) -> Double {
    let dx = x1 - x2
    let dy = y1 - y2
    return jsHypot(dx, dy)
}
