/**
 Шаг симуляции. Раздел дизайна 9: правила должны работать без экрана,
 поэтому время идёт фиксированными шагами, а не по кадрам браузера.

 Шаг — 1/60 с. Правила обновляются в одном порядке: кот, враги, бросок,
 возраст и способности, волны.
 */
import Foundation

/// Длительность шага симуляции, с.
public let STEP: Double = 1.0 / 60.0

/**
 Один шаг: время идёт вперёд, правила обновляют состояние.
 Обновляются кот, враги, броски, возраст со способностями и волны.
 */
public func step(_ state: GameState, _ dt: Double) {
    // Партия, которая кончилась, больше не живёт.
    guard state.phase == .intro || state.phase == .fight else { return }

    state.stepHits?.removeAll(keepingCapacity: true)
    state.damageSource = nil
    state.time += dt
    updateCat(state, dt)
    updateEnemies(state, dt)
    // Смерть фиксируется до взросления: лечение при смене возраста не оживляет кота.
    if checkOutcome(state) == .lost { return }
    updateLunge(state, dt)
    if isDead(state) { _ = checkOutcome(state); return }
    updateAge(state)
    updateAbilities(state, dt)
    updateWaves(state, dt)
    if state.phase == .fight { updateRoomHint(state) }
    _ = checkOutcome(state)
}

/**
 Прокручивает партию на целое число шагов. Дробный остаток шага
 отбрасывается: симуляция идёт фиксированными шагами.
 */
public func advance(_ state: GameState, _ seconds: Double) {
    let count = Int((seconds / STEP).rounded(.down))
    for _ in 0..<count {
        step(state, STEP)
    }
}
