/** Волны, комнаты и состав врагов. Раздел дизайна 6.5. */

/// Волны одной комнаты.
public struct WaveRoom: Sendable {
    /// Комната.
    public let id: RoomId
    /// Первая волна комнаты.
    public let from: Int
    /// Последняя волна комнаты.
    public let to: Int

    public init(id: RoomId, from: Int, to: Int) {
        self.id = id
        self.from = from
        self.to = to
    }
}

/// Доли врагов в волне, в процентах.
public struct WaveMix: Sendable {
    /// Доля обычной мыши.
    public let mouse: Double
    /// Доля таракана.
    public let cockroach: Double
    /// Доля ядовитых.
    public let poison: Double

    public init(mouse: Double, cockroach: Double, poison: Double) {
        self.mouse = mouse
        self.cockroach = cockroach
        self.poison = poison
    }
}

/// Босс партии.
public struct BossDef: Sendable {
    /// Волна босса.
    public let wave: Int
    /// Доля волны, которая остаётся после босса.
    public let afterShare: Double
    /// Вид босса.
    public let kind: EnemyKind

    public init(wave: Int, afterShare: Double, kind: EnemyKind) {
        self.wave = wave
        self.afterShare = afterShare
        self.kind = kind
    }
}

/// Волны, комнаты и состав врагов.
public enum WAVES {
    /// Сколько всего волн.
    public static let total: Int = 15

    /// Интервал появления падает с 2,4 с на первой волне до 0,8 с на пятнадцатой.
    private static let firstSpawnInterval: Double = 2.4
    private static let lastSpawnInterval: Double = 0.8

    /// Какие волны проходят в какой комнате.
    public static let rooms: [WaveRoom] = [
        WaveRoom(id: .kitchen, from: 1, to: 5),
        WaveRoom(id: .pantry, from: 6, to: 10),
        WaveRoom(id: .attic, from: 11, to: 15),
        WaveRoom(id: .library, from: 16, to: 20),
        WaveRoom(id: .workshop, from: 21, to: 25),
        WaveRoom(id: .greenhouse, from: 26, to: 30),
    ]

    /// Доли обычной мыши, таракана и ядовитых, в процентах.
    public static let mix: [RoomId: WaveMix] = [
        .kitchen: WaveMix(mouse: 70, cockroach: 20, poison: 10),
        .pantry: WaveMix(mouse: 45, cockroach: 30, poison: 25),
        .attic: WaveMix(mouse: 35, cockroach: 35, poison: 30),
        .library: WaveMix(mouse: 60, cockroach: 25, poison: 15),
        .workshop: WaveMix(mouse: 50, cockroach: 30, poison: 20),
        .greenhouse: WaveMix(mouse: 40, cockroach: 35, poison: 25),
    ]

    /// С какой волны появляются ядовитые.
    public static let poisonFromWave: Int = 3

    /// С какой волны появляются враги с баффами.
    public static let buffFromWave: Int = 2

    /// Доля врагов с баффами.
    public static let buffShare: Double = 0.08

    /// Босс.
    public static let boss = BossDef(wave: 15, afterShare: 0.6, kind: .rat)

    /// Сколько длится объявление волны перед её началом, с.
    public static let introTime: Double = 1.5

    /// Какой обычный враг заменяется врагом с баффом.
    public static let buffReplaces: [EnemyKind: EnemyKind] = [
        .mouse: .boostMouse,
        .cockroach: .fullCockroach,
        .poisonMouse: .poisonMouse,
        .poisonCockroach: .poisonCockroach,
        .boostMouse: .boostMouse,
        .fullCockroach: .fullCockroach,
        .goldMouse: .goldMouse,
        .rat: .rat,
    ]

    /**
     Номер волны приводится к допустимому: волны считаются с единицы, их
     `WAVES.total` штук. Любое число — дробное, отрицательное, NaN и
     Infinity — даёт номер волны, при котором числа игры не ломаются.

     - Parameter n: номер волны как его дали.
     */
    public static func clampWave(_ n: Double) -> Int {
        guard n.isFinite else { return 1 }
        // Math.round(x) в TS — это floor(x + 0.5).
        let rounded = (n + 0.5).rounded(.down)
        return Int(min(max(rounded, 1), Double(total)))
    }

    /// Сколько врагов в волне.
    public static func enemyCount(_ n: Double) -> Int {
        6 + 3 * clampWave(n)
    }

    /// Интервал между появлениями врагов, с.
    public static func spawnInterval(_ n: Double) -> Double {
        firstSpawnInterval
            + (lastSpawnInterval - firstSpawnInterval) * (Double(clampWave(n)) - 1)
            / Double(total - 1)
    }

    /// Множитель скорости врагов в волне.
    public static func speedMultiplier(_ n: Double) -> Double {
        1 + 0.05 * (Double(clampWave(n)) - 1)
    }
}
