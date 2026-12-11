/** Общее правило приоритета видимой цели для игрока и бота. */

/**
 Видимая под курсором цель: вещь или враг.

 Порядок выбора задан ядром: сначала враг, потом вещь.
 */
public enum FieldTarget: Sendable, Equatable {
    /// Находка на мебели.
    case item(id: Int)
    /// Враг на поле.
    case enemy(id: Int)
}

/// Что находится под точкой нажатия: враг или вещь.
public func targetAt(_ state: GameState, _ x: Double, _ y: Double) -> FieldTarget? {
    let item = tapItem(state, x, y)
    let behindFurniture = item != nil && FURNITURE.rects(state.wave.room).contains { rect in
        x >= rect.x && x <= rect.x + rect.w && y >= rect.y && y <= rect.y + rect.h
    }
    for enemy in state.enemies {
        if behindFurniture {
            let catDx = enemy.x - state.cat.x
            let catDy = enemy.y - state.cat.y
            let catDistance = jsHypot(catDx, catDy)
            if catDistance > SCREEN.biteRadius { continue }
        }
        let dx = enemy.x - x
        let dy = enemy.y - y
        let distance = jsHypot(dx, dy)
        if distance <= ENEMIES.def(enemy.kind).radius + 12 {
            return .enemy(id: enemy.id)
        }
    }
    if let item {
        return .item(id: item.id)
    }
    return nil
}
