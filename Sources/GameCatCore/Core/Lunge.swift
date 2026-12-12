/**
 Бросок кота и очередь целей. Раздел дизайна 6.1, 6.2.

 Игрок нажимает на врага — кот бросается и съедает его. Цели ставятся в
 очередь: кот обслуживает их по одной, очередь до трёх. Промах по пустому
 полу не наказывается, но и цели не добавляет.
 */

/** Насколько близко кот должен подойти к врагу, чтобы укусить, px. */
private let biteReach: Double = 8

/**
 Ставит цель в очередь броска.
 Возвращает false, если очередь уже полна или врага нет.
 */
public func requestTarget(_ state: GameState, _ enemyId: Int) -> Bool {
    guard state.enemies.contains(where: { $0.id == enemyId }) else { return false }
    if state.cat.targetQueue.count >= CAT.queueSize { return false }
    if state.cat.currentTarget == enemyId { return false }
    if state.cat.targetQueue.contains(enemyId) { return false }
    state.cat.targetQueue.append(enemyId)
    return true
}

/// Позиция кота.
public func catPosition(_ state: GameState) -> Vec {
    Vec(x: state.cat.x, y: state.cat.y)
}

/// Бросается ли кот сейчас.
public func isLunging(_ state: GameState) -> Bool {
    state.cat.lungePhase != .idle
}

/// Наносит врагу одно попадание. Враг с последним попаданием исчезает.
public func hitEnemy(_ state: GameState, _ enemy: EnemyState) {
    enemy.hp -= 1
    state.register(enemy, method: .bite)
    if enemy.hp <= 0 {
        eatEnemy(state, enemy)
        killEnemy(state, enemy)
    }
}

/// Обновляет бросок: движение к цели, укус и возврат.
public func updateLunge(_ state: GameState, _ dt: Double) {
    let cat = state.cat

    // Взятие цели и движение в одном шаге: кот не должен «стоять» лишний кадр.
    if cat.lungePhase == .idle && !cat.targetQueue.isEmpty {
        let next = cat.targetQueue.removeFirst()
        if findEnemy(state, next) != nil {
            cat.currentTarget = next
            cat.lungePhase = .toTarget
            cat.lungeTimer = 0
        } else {
            // Цели уже нет — пропускаем её и берём следующую.
            cat.currentTarget = nil
        }
    }

    if cat.lungePhase == .toTarget {
        let enemy = cat.currentTarget.flatMap { findEnemy(state, $0) }
        guard let enemy else {
            cat.lungePhase = .return
            return
        }
        cat.lungeTimer += dt
        let speed = effectiveLungeSpeed(state)
        let dx = enemy.x - cat.x
        let dy = enemy.y - cat.y
        let length = lengthOrOne(dx, dy)
        let reach = ENEMIES.def(enemy.kind).radius + biteReach
        if length <= reach {
            cat.lungePhase = .bite
            cat.biteTimer = CAT.biteTime
            return
        }
        // Движение не перескакивает через цель: иначе кот будет ходить вокруг
        // врага и никогда не дойдёт до него.
        let travel = min(speed * dt, length - reach)
        cat.x += (dx / length) * travel
        cat.y += (dy / length) * travel
        // Бросок не дольше `CAT.lungeMaxTime` — иначе кот возвращается.
        if cat.lungeTimer >= CAT.lungeMaxTime { cat.lungePhase = .return }
        return
    }

    if cat.lungePhase == .bite {
        cat.biteTimer -= dt
        if cat.biteTimer <= 0 {
            if let target = cat.currentTarget, let enemy = findEnemy(state, target) {
                hitEnemy(state, enemy)
            }
            cat.currentTarget = nil
            cat.lungePhase = .return
        }
        return
    }

    if cat.lungePhase == .return {
        let dx = SCREEN.catX - cat.x
        let dy = SCREEN.catY - cat.y
        let length = jsHypot(dx, dy)
        if length <= 1 {
            cat.currentTarget = nil
            cat.x = SCREEN.catX
            cat.y = SCREEN.catY
            cat.lungePhase = .idle
            cat.lungeTimer = 0
            return
        }
        // Возврат не перескакивает через центр: иначе кот будет ходить вокруг
        // него и никогда не остановится.
        let speed = CAT.returnSpeed
        let travel = min(speed * dt, length)
        cat.x += (dx / length) * travel
        cat.y += (dy / length) * travel
    }
}

/// Ищет врага по номеру.
private func findEnemy(_ state: GameState, _ id: Int) -> EnemyState? {
    state.enemies.first { $0.id == id }
}

/// Длина вектора; нулевая длина заменяется единицей, как в оригинале.
private func lengthOrOne(_ dx: Double, _ dy: Double) -> Double {
    let length = jsHypot(dx, dy)
    return length > 0 ? length : 1
}
