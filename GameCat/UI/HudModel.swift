import Foundation
import GameCatCore

/**
 Модель шкал: что именно показывать над полем.

 Модель отделена от отрисовки, как в веб-версии (`src/game/hud.ts`): считает
 модель — функция `hudModel`, рисует — `HudLayer`. Так шкалы можно проверять
 тестами без SpriteKit.

 Здесь нет ни одного импорта UIKit или SpriteKit: только данные.
 */

/// Что показывают шкалы.
struct HudModel: Sendable {
    /// Сколько вещей найдено в текущей комнате.
    var found: Int
    /// Сколько вещей спрятано в комнате.
    var total: Int
    /// Сколько вещей найдено за партию.
    var foundInRun: Int
    /// Сколько вещей спрятано за партию.
    var totalInRun: Int
    /// Доля здоровья, 0..1.
    var health: Double
    /// Здоровье числами.
    var healthText: String
    /// Доля сытости, 0..1.
    var hunger: Double
    /// Сытость числами.
    var hungerText: String
    /// Доля опыта до следующего возраста, 0..1.
    var xp: Double
    /// Подпись возраста.
    var xpText: String
    /// Номер волны.
    var wave: Int
    /// Название комнаты.
    var room: String
    /// Возраст кота.
    var age: CatAge
    /// Готов ли крик.
    var yellReady: Bool
    /// Крик ещё не открыт по возрасту.
    var yellLocked: Bool
    /// Остаток перезарядки крика, 0..1.
    var yellCooldown: Double
    /// Доступен ли клубок.
    var canBall: Bool
    /// Клубок ещё не открыт по возрасту.
    var ballLocked: Bool
    /// Через сколько секунд клубок снова можно кинуть.
    var ballCooldown: Double
    /// Доступен ли лазер.
    var canLaser: Bool
    /// Лазер открыт по возрасту.
    var laserUnlocked: Bool
    /// Сколько врагов убито в волне.
    var waveKilled: Int
    /// Сколько врагов запланировано в волне.
    var waveTotal: Int
    /// Счёт партии, набранный к текущему моменту.
    var score: Int
    /// Подсказка игроку, если она нужна.
    var hint: String
}

/// Названия возрастов по-русски.
private enum AgeNames {
    static let text: [CatAge: String] = [
        .kitten: "Котёнок",
        .teen: "Подросток",
        .adult: "Взрослый",
        .senior: "Пожилой",
    ]

    /// Подпись возраста.
    static func name(_ age: CatAge) -> String {
        text[age] ?? "Котёнок"
    }
}

/// Считает модель шкал по состоянию партии.
///
/// - Parameter state: партия.
func hudModel(state: GameState) -> HudModel {
    let cat = state.cat
    let health = cat.maxHealth > 0 ? cat.health / cat.maxHealth : 0
    let hunger = cat.maxHunger > 0 ? cat.hunger / cat.maxHunger : 0

    let progress = roomProgress(state)
    return HudModel(
        found: state.roomFound,
        total: progress.total,
        foundInRun: state.stats.itemsUsed,
        totalInRun: progress.totalInRun,
        health: clamp01(health),
        healthText: "\(max(0, Int((cat.health + 0.5).rounded(.down))))",
        hunger: clamp01(hunger),
        hungerText: "\(max(0, Int((cat.hunger + 0.5).rounded(.down))))",
        xp: xpProgress(state),
        xpText: AgeNames.name(cat.age),
        wave: state.wave.number,
        room: roomName(state),
        age: cat.age,
        yellReady: canUseAbility(state, .yell),
        yellLocked: !hasAbility(state, .yell),
        yellCooldown: yellCooldownRatio(state),
        canBall: canUseAbility(state, .ball),
        ballLocked: !hasAbility(state, .ball),
        ballCooldown: max(0, cat.ballCooldown),
        canLaser: canUseAbility(state, .laser),
        laserUnlocked: hasAbility(state, .laser),
        waveKilled: state.wave.killed,
        waveTotal: state.wave.total,
        score: Int(liveScore(state).rounded()),
        hint: state.phase == .intro ? "Приготовься к поиску…" : (state.roomFound == 0 ? "Найди вещи из списка внизу" : "")
    )
}

/// Название комнаты партии: по номеру волны, а если оно пустое — по комнате волны.
private func roomName(_ state: GameState) -> String {
    let byWave = waveRoomName(state.wave.number)
    if !byWave.isEmpty { return byWave }
    return ROOM_NAMES.name(state.wave.room)
}

/// Доля опыта до следующего возраста, 0..1.
private func xpProgress(_ state: GameState) -> Double {
    let ageIndex = STAGE_ORDER.all.firstIndex(of: state.cat.age) ?? 0
    let nextIndex = ageIndex + 1
    guard nextIndex < STAGE_ORDER.all.count else { return 1 }
    let next = STAGE_ORDER.all[nextIndex]

    let from = thresholdFor(state.cat.age)
    let to = thresholdFor(next)
    if to <= from { return 1 }
    return clamp01((state.cat.xp - from) / (to - from))
}

/// Порог опыта для возраста; у котёнка его нет.
private func thresholdFor(_ age: CatAge) -> Double {
    switch age {
    case .teen: return CAT.xpThresholds.teen
    case .adult: return CAT.xpThresholds.adult
    case .senior: return CAT.xpThresholds.senior
    case .kitten: return 0
    }
}

/// Остаток перезарядки крика, 0..1.
private func yellCooldownRatio(_ state: GameState) -> Double {
    let total = effectiveYellCooldown(state)
    if total <= 0 { return 0 }
    return clamp01(state.cat.yellCooldown / total)
}

/// Доля в пределах 0..1.
private func clamp01(_ value: Double) -> Double {
    if !value.isFinite { return 0 }
    return min(1, max(0, value))
}
