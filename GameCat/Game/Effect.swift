import GameCatCore

/**
 Игровые эффекты: укус, промах, яд, смена возраста и комнаты.

 Эффекты живут в игровом слое, а не в ядре: ядро считает правила, а эффекты
 только показывают, что произошло. Каждый эффект имеет свой срок — исчезает,
 когда время вышло.
 */
struct Effect: Hashable {
    /// Вид эффекта.
    var kind: EffectKind
    /// Игровое время, когда эффект заканчивается.
    var until: Double
    /// Точка эффекта в логических пикселях.
    var x: Double
    var y: Double
    /// Надпись, если эффект с текстом.
    var text: String?
}

/// Длительность эффекта по его виду, с.
func effectDuration(_ kind: EffectKind) -> Double {
    switch kind {
    case .bite: return EFFECTS.bite
    case .miss: return EFFECTS.miss
    case .poison: return EFFECTS.poison
    case .age: return EFFECTS.age
    case .room: return EFFECTS.room
    case .yell: return EFFECTS.yell
    case .laser: return EFFECTS.laser
    case .hurt: return EFFECTS.hurt
    case .pickup: return EFFECTS.pickup
    case .itemBuff: return EFFECTS.itemBuff
    }
}

/// Добавляет эффект: повторный эффект того же вида продлевает старый.
func addEffect(
    _ effects: inout [Effect],
    _ kind: EffectKind,
    _ now: Double,
    x: Double? = nil,
    y: Double? = nil,
    text: String? = nil
) {
    let until = now + effectDuration(kind)
    let separatePickup = kind == .pickup || kind == .itemBuff || kind == .bite
    if let index = effects.firstIndex(where: { $0.kind == kind }), !separatePickup {
        effects[index].until = max(effects[index].until, until)
        if let x { effects[index].x = x }
        if let y { effects[index].y = y }
        if let text { effects[index].text = text }
        return
    }
    effects.append(Effect(kind: kind, until: until, x: x ?? 0, y: y ?? 0, text: text))
}

/// Эффекты, которые ещё не истекли.
func activeEffects(_ effects: [Effect], _ now: Double) -> [Effect] {
    effects.filter { $0.until > now }
}

/// Есть ли сейчас эффект такого вида.
func hasEffect(_ effects: [Effect], _ now: Double, _ kind: EffectKind) -> Bool {
    effects.contains { $0.kind == kind && $0.until > now }
}

/// Убирает истёкшие эффекты.
func pruneEffects(_ effects: inout [Effect], _ now: Double) {
    effects.removeAll { $0.until <= now }
}

/// Сколько секунд осталось до конца эффекта.
func effectLeft(_ effect: Effect, _ now: Double) -> Double {
    max(0, effect.until - now)
}

/// Подпись раскрывает содержимое только после успешного подбора.
func pickupText(_ item: FindDef, hunger: Double, health: Double) -> String {
    if let buff = item.buff {
        let label: String
        switch buff.kind {
        case .haste: label = "Разгон ×\(buff.strength.formatted())"
        case .full: label = "Сытость не падает"
        case .doubleXp: label = "Опыт ×\(buff.strength.formatted())"
        }
        return "\(item.name): \(label) · \(buff.duration.formatted()) с"
    }
    if item.health > 0 {
        return health > 0 ? "\(item.name): +\(health.formatted()) к здоровью" : "\(item.name): здоровье полное"
    }
    if item.hunger > 0 {
        return hunger > 0 ? "\(item.name): +\(hunger.formatted()) к сытости" : "\(item.name): кот сыт"
    }
    return item.name
}
