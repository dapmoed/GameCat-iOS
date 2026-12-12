/**
 Враги: появление, движение, укусы и воровство. Раздел диаграммы 6.3, 6.5.

 Враг ползёт к центру по прямой. Таракан идёт зигзагом, золотая мышь
 держит направление появления и пробегает комнату насквозь. У кота враг
 кусает, а ядовитый — ворует сытость. Оглушённый враг лежит на спине:
 не ползёт и не действует.

 Враг, который появился из-под мебели, сперва выползает из-за кромки и
 только потом ползёт к коту.
 */
import Foundation

/** Насколько сильно таракан уходит в сторону от прямой к центру, рад. */
private let zigzagAngle: Double = 0.45

/** Как быстро меняется зигзаг, рад/с. */
private let zigzagSpeed: Double = 2.4

/** Отступ врага за край экрана, px: за ним он считается ушедшим. */
private let edgeMargin: Double = 40

/** Минимальная скорость выхода из-под мебели, px/с. */
private let emergeSpeed: Double = 60

/** На каком расстоянии враг считается дошедшим до точки вдоль мебели, px. */
private let railReached: Double = 3

/** Допуск таймеров, с: время накапливается шагами, и остаток может быть ненулевым. */
private let timerEps: Double = 1e-9

/**
 Появляет врага в точке.

 - Parameters:
   - state: партия.
   - kind: вид врага.
   - x: точка появления по X.
   - y: точка появления по Y.
   - edge: кромка мебели, из-под которой враг выходит.
   - rail: точка вдоль мебели, до которой враг ползёт после выхода из-под неё.
 */
public func spawnEnemy(
    _ state: GameState,
    _ kind: EnemyKind,
    _ x: Double,
    _ y: Double,
    edge: FurnitureEdge? = nil,
    rail: Vec? = nil
) -> EnemyState {
    let def = ENEMIES.def(kind)
    // Направление появления: от края к центру. Золотая мышь его не меняет —
    // она пробегает комнату насквозь и уходит за другой край.
    let dx = SCREEN.catX - x
    let dy = state.homeY - y
    let length = lengthOrOne(dx, dy)
    let enemy = EnemyState(
        id: state.nextEnemyId,
        kind: kind,
        x: x,
        y: y,
        hp: def.hits,
        biteTimer: def.bite?.every ?? 0,
        stealTimer: def.steal?.every ?? 0,
        dirX: dx / length,
        dirY: dy / length,
        zigzagPhase: 0,
        stunUntil: 0,
        // Время появления: от него считается, как быстро врага убрали, и сколько
        // он принёс очков.
        appearedAt: state.time,
        edge: edge,
        rail: rail
    )
    state.nextEnemyId += 1
    state.enemies.append(enemy)
    return enemy
}

/// Враг у кота: в радиусе укуса.
public func enemiesAtCat(_ state: GameState) -> [EnemyState] {
    state.enemies.filter { inContact(state, $0) }
}

/**
 Убирает врага из партии.

 Враг, убранный игроком, приносит очки: вес по виду, умноженный на долю за
 скорость уборки. Сбежавшие враги сюда не попадают — очков они не дают.
 */
public func killEnemy(_ state: GameState, _ enemy: EnemyState) {
    guard let index = state.enemies.firstIndex(where: { $0 === enemy }) else { return }
    state.enemies.remove(at: index)
    state.cat.targetQueue.removeAll { $0 == enemy.id }
    state.wave.eaten += 1
    state.wave.killed += 1
    state.stats.kills += 1
    let points = min(enemyScore(state, enemy), max(0, 150 - state.roomEnemyScore))
    state.roomEnemyScore += points
    state.stats.enemyScore += points
}

/// Обновляет всех врагов: движение, укусы, воровство, уход за край.
public func updateEnemies(_ state: GameState, _ dt: Double) {
    let multiplier = difficultySpeedMultiplier(state.difficulty, state.wave.number)
    var survivors: [EnemyState] = []

    for enemy in state.enemies {
        // Оглушённый враг лежит на спине: не ползёт и не действует, но остаётся
        // на поле — иначе волна не сможет закончиться.
        if state.time >= enemy.stunUntil {
            moveEnemy(enemy, dt, multiplier, state.homeY)
            actOnCat(state, enemy, dt)
        }

        if isOffScreen(enemy) {
            // Ушедший враг не считается съеденным, но волна должна закончиться:
            // её «съедено» считается по числу появившихся и ушедших.
            state.cat.targetQueue.removeAll { $0 == enemy.id }
            state.wave.eaten += 1
            continue
        }
        survivors.append(enemy)
    }

    state.enemies = survivors
}

/// Двигает врага к центру (или насквозь) и вбок, если он зигзагорит.
private func moveEnemy(_ enemy: EnemyState, _ dt: Double, _ multiplier: Double, _ homeY: Double) {
    let def = ENEMIES.def(enemy.kind)
    let speed = def.speed * multiplier

    // Враг из-под мебели сперва выползает из-за кромки, потом бежит вдоль
    // мебели к той её части, что ближе к коту, и уже оттуда идёт на кота.
    if let edge = enemy.edge {
        let value = edge.axis == .x ? enemy.y : enemy.x
        // Враг выходит, пока от кромки не отойдёт весь его силуэт: пока край
        // силуэта под мебелью, слой мебели закрывает врага наполовину.
        if !clearedEdge(value, edge, def.spriteHalf) {
            let outward = outwardDirection(edge)
            enemy.dirX = outward.x
            enemy.dirY = outward.y
            let speedOut = max(speed, emergeSpeed)
            enemy.x += outward.x * speedOut * dt
            enemy.y += outward.y * speedOut * dt
            return
        }
        if let rail = enemy.rail {
            let dx = rail.x - enemy.x
            let dy = rail.y - enemy.y
            let length = jsHypot(dx, dy)
            if length > railReached {
                enemy.dirX = dx / length
                enemy.dirY = dy / length
                enemy.x += enemy.dirX * speed * dt
                enemy.y += enemy.dirY * speed * dt
                return
            }
            enemy.rail = nil
            // Враг дошёл до точки вдоль мебели и больше не привязан к кромке:
            // дальше он идёт к коту сам, и слой мебели не должен закрывать его по
            // краю шкафа, к которому он уже не относится.
            enemy.edge = nil
        }
    }

    if enemy.kind == .goldMouse {
        // Золотая мышь держит направление появления и пробегает комнату насквозь.
        enemy.x += enemy.dirX * speed * dt
        enemy.y += enemy.dirY * speed * dt
        return
    }

    let dx = SCREEN.catX - enemy.x
    let dy = homeY - enemy.y
    let length = lengthOrOne(dx, dy)
    let baseAngle = atan2(dy, dx)

    if enemy.kind == .cockroach {
        // Таракан ползёт зигзагом: направление качается в обе стороны.
        enemy.zigzagPhase += zigzagSpeed * dt
        let angle = baseAngle + sin(enemy.zigzagPhase) * zigzagAngle
        enemy.dirX = cos(angle)
        enemy.dirY = sin(angle)
    } else {
        enemy.dirX = dx / length
        enemy.dirY = dy / length
    }

    enemy.x += enemy.dirX * speed * dt
    enemy.y += enemy.dirY * speed * dt
}

/// Враг у кота кусает или ворует сытость.
private func actOnCat(_ state: GameState, _ enemy: EnemyState, _ dt: Double) {
    let def = ENEMIES.def(enemy.kind)
    guard inContact(state, enemy) else { return }

    if let bite = def.bite {
        enemy.biteTimer -= dt
        // Сравнение с допуском: время накапливается шагами, и на ровном
        // периоде таймер может остаться на крошечном остатке.
        if enemy.biteTimer <= timerEps {
            let damage = difficultyBiteDamage(state.difficulty, bite.damage)
            damageCat(state, effectiveBiteDamage(state, damage))
            // После действия — пауза `CAT.minActionDelay`.
            enemy.biteTimer = max(bite.every, CAT.minActionDelay)
        }
    }

    if let steal = def.steal {
        enemy.stealTimer -= dt
        if enemy.stealTimer <= timerEps {
            feedCat(state, -steal.hunger)
            enemy.stealTimer = max(steal.every, CAT.minActionDelay)
        }
    }
}

/// Расстояние от врага до кота.
public func inContact(_ state: GameState, _ enemy: EnemyState) -> Bool {
    jsHypot(enemy.x - state.cat.x, enemy.y - state.cat.y) <= SCREEN.biteRadius
}

/// Враг ушёл за край экрана.
private func isOffScreen(_ enemy: EnemyState) -> Bool {
    enemy.x < -edgeMargin
        || enemy.x > SCREEN.width + edgeMargin
        || enemy.y < -edgeMargin
        || enemy.y > SCREEN.height + edgeMargin
}

/// Длина вектора; нулевая длина заменяется единицей, как в оригинале.
private func lengthOrOne(_ dx: Double, _ dy: Double) -> Double {
    let length = jsHypot(dx, dy)
    return length > 0 ? length : 1
}
