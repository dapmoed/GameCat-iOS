/**
 Длительность игровых эффектов. Раздел дизайна 6.8, 8.
 */

/// Виды игровых эффектов.
public enum EffectKind: String, CaseIterable, Sendable, Codable {
    case bite
    case miss
    case poison
    case age
    case room
    case yell
    case laser
    case hurt
    case pickup
    case itemBuff
}

/// Длительности игровых эффектов, с.
public enum EFFECTS {
    /// Укус или попадание снаряда: вспышка в точке.
    public static let bite: Double = 0.25
    /// Промах: кружок в точке нажатия.
    public static let miss: Double = 0.4
    /// Отравление: зелёная пелена на экране.
    public static let poison: Double = 1.2
    /// Смена возраста: надпись.
    public static let age: Double = 1.6
    /// Смена комнаты: надпись.
    public static let room: Double = 1.6
    /// Крик: кот кричит.
    public static let yell: Double = 0.6
    /// Лазер: вспышка от глаз кота.
    public static let laser: Double = 0.35
    /// Кот получил урон.
    public static let hurt: Double = 0.4
    /// Подпись после подбора и после получения баффа.
    public static let pickup: Double = 1.65
    public static let itemBuff: Double = 1.65
}
