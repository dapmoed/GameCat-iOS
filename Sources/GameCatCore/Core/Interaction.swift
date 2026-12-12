/** Общее правило приоритета видимой цели для игрока и бота. */

/**
 Видимая под курсором цель: вещь или враг.

 Приоритет слоёв: нападающий, находка, видимый враг вне мебели.
 */
public enum FieldTarget: Sendable, Equatable {
    /// Находка на мебели.
    case item(id: Int)
    /// Враг на поле.
    case enemy(id: Int)
}

/// Что находится под точкой нажатия: враг или вещь.
public func targetAt(_ state: GameState, _ x: Double, _ y: Double) -> FieldTarget? {
    guard state.phase == .fight else { return nil }
    func covers(_ enemy: EnemyState) -> Bool {
        jsHypot(enemy.x - x, enemy.y - y) <= ENEMIES.def(enemy.kind).radius + 12
    }
    if let front = state.enemies.last(where: { inContact(state, $0) && covers($0) }) {
        return .enemy(id: front.id)
    }
    if let item = tapItem(state, x, y) { return .item(id: item.id) }
    if state.artwork?.occludes(x, y) ?? FURNITURE.rects(state.wave.room).contains(where: {
        x >= $0.x && x <= $0.x + $0.w && y >= $0.y && y <= $0.y + $0.h
    }) { return nil }
    return state.enemies.last(where: covers).map { .enemy(id: $0.id) }
}
