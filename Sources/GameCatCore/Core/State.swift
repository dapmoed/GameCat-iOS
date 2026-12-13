/**
 Состояние партии. Раздел дизайна 6.8: игра — это состояние, которое
 меняется по шагам. Здесь только данные; правила живут в `Sources/GameCatCore/Core/`.

 В TypeScript состояние мутируется по ссылке, поэтому в Swift это классы, а
 не структуры: правила меняют состояние на месте.
 */
/// Точка на экране.
public struct Vec: Sendable, Equatable, Codable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

/// Фаза партии.
public enum Phase: String, Sendable, Codable {
    case menu
    case intro
    case fight
    case upgrade
    case won
    case lost
}

/// Фаза броска кота.
public enum LungePhase: String, Sendable, Codable {
    case idle
    case toTarget
    case bite
    case `return`
}

/// Активный бафф: вид, множитель и время окончания.
public final class BuffState: Codable {
    /// Вид баффа.
    public var kind: BuffKind
    /// Множитель эффекта.
    public var strength: Double
    /// Игровое время, когда бафф заканчивается.
    public var until: Double

    public init(kind: BuffKind, strength: Double, until: Double) {
        self.kind = kind
        self.strength = strength
        self.until = until
    }
}

/// Состояние кота.
public final class CatState: Codable {
    /// Позиция кота.
    public var x: Double
    public var y: Double
    /// Возраст кота.
    public var age: CatAge
    /// Здоровье.
    public var health: Double
    /// Запас здоровья.
    public var maxHealth: Double
    /// Сытость.
    public var hunger: Double
    /// Запас сытости.
    public var maxHunger: Double
    /// Накопленный опыт.
    public var xp: Double
    /// До какого времени действует отравление.
    public var poisonUntil: Double
    /// Активные баффы.
    public var buffs: [BuffState]
    /// Очередь целей броска.
    public var targetQueue: [Int]
    /// Текущая цель броска.
    public var currentTarget: Int?
    /// Фаза броска.
    public var lungePhase: LungePhase
    /// Сколько длится текущий бросок.
    public var lungeTimer: Double
    /// Сколько длится укус.
    public var biteTimer: Double
    /// Через сколько секунд крик снова доступен.
    public var yellCooldown: Double
    /// Через сколько секунд лазер снова сработает.
    public var laserCooldown: Double
    /// Через сколько секунд можно снова бросить клубок.
    public var ballCooldown: Double
    /// Куда лазер ударил в последний раз: нужно для рисунка луча.
    public var laserTarget: Vec?

    public init(
        x: Double,
        y: Double,
        age: CatAge,
        health: Double,
        maxHealth: Double,
        hunger: Double,
        maxHunger: Double
    ) {
        self.x = x
        self.y = y
        self.age = age
        self.health = health
        self.maxHealth = maxHealth
        self.hunger = hunger
        self.maxHunger = maxHunger
        xp = 0
        poisonUntil = 0
        buffs = []
        targetQueue = []
        currentTarget = nil
        lungePhase = .idle
        lungeTimer = 0
        biteTimer = 0
        yellCooldown = 0
        laserCooldown = 0
        ballCooldown = 0
        laserTarget = nil
    }
}

/// Состояние врага.
public final class EnemyState: Codable {
    /// Номер врага в партии.
    public var id: Int
    /// Вид врага.
    public var kind: EnemyKind
    /// Позиция.
    public var x: Double
    public var y: Double
    /// Сколько попаданий осталось.
    public var hp: Int
    /// Таймер до следующего укуса.
    public var biteTimer: Double
    /// Таймер до следующего воровства.
    public var stealTimer: Double
    /// Направление движения.
    public var dirX: Double
    public var dirY: Double
    /// Фаза зигзага.
    public var zigzagPhase: Double
    /// До какого времени враг оглушён и лежит на спине.
    public var stunUntil: Double
    /// Когда враг появился на поле.
    public var appearedAt: Double
    /// Кромка мебели, из-под которой враг выходит.
    public var edge: FurnitureEdge?
    /// Точка вдоль мебели, до которой враг ползёт после выхода из-под неё.
    public var rail: Vec?

    public init(
        id: Int,
        kind: EnemyKind,
        x: Double,
        y: Double,
        hp: Int,
        biteTimer: Double,
        stealTimer: Double,
        dirX: Double,
        dirY: Double,
        zigzagPhase: Double,
        stunUntil: Double,
        appearedAt: Double,
        edge: FurnitureEdge?,
        rail: Vec?
    ) {
        self.id = id
        self.kind = kind
        self.x = x
        self.y = y
        self.hp = hp
        self.biteTimer = biteTimer
        self.stealTimer = stealTimer
        self.dirX = dirX
        self.dirY = dirY
        self.zigzagPhase = zigzagPhase
        self.stunUntil = stunUntil
        self.appearedAt = appearedAt
        self.edge = edge
        self.rail = rail
    }
}

/// Летящий снаряд кота: бросок клубка.
public final class ProjectileState: Codable {
    /// Номер снаряда в партии.
    public var id: Int
    /// Позиция.
    public var x: Double
    public var y: Double
    /// Направление полёта.
    public var dirX: Double
    public var dirY: Double
    /// Номер цели, если она ещё жива.
    public var targetId: Int?

    public init(id: Int, x: Double, y: Double, dirX: Double, dirY: Double, targetId: Int?) {
        self.id = id
        self.x = x
        self.y = y
        self.dirX = dirX
        self.dirY = dirY
        self.targetId = targetId
    }
}

/// Находка на мебели: вид и содержимое заданы самой вещью.
public final class ItemState: Codable {
    public var id: Int
    /// Вид находки: он же её имя, картинка и содержимое.
    public var objectKey: String?
    public var kind: FindKind
    public var room: RoomId
    public var x: Double
    public var y: Double

    public init(id: Int, kind: FindKind, room: RoomId, x: Double, y: Double) {
        self.id = id
        self.kind = kind
        self.room = room
        self.x = x
        self.y = y
    }
}

/// Состояние волны.
public final class WaveState: Codable {
    /// Номер волны, с единицы.
    public var number: Int
    /// Комната волны.
    public var room: RoomId
    /// Сколько врагов появилось.
    public var spawned: Int
    /// Сколько врагов съедено.
    public var eaten: Int
    /// Сколько врагов убито за волну: без ушедших за экран.
    public var killed: Int
    /// Сколько врагов в волне, без босса.
    public var total: Int
    /// Крыса уже появилась.
    public var bossSpawned: Bool
    /// Время до следующего врага.
    public var nextSpawnIn: Double
    /// Время до начала волны.
    public var introTimer: Double
    /// Состав волны: виды врагов в порядке появления.
    public var composition: [EnemyKind]

    public init(number: Int, room: RoomId) {
        self.number = number
        self.room = room
        spawned = 0
        eaten = 0
        killed = 0
        total = 0
        bossSpawned = false
        nextSpawnIn = 0
        introTimer = 0
        composition = []
    }
}

/// Статистика партии.
public final class GameStats: Codable {
    /// Сколько врагов съедено.
    public var kills: Int = 0
    /// Сколько предметов взято.
    public var itemsUsed: Int = 0
    /// Сколько здоровья потеряно.
    public var damageTaken: Double = 0
    /// Сколько ядовитых врагов съедено.
    public var poisonEaten: Int = 0
    /// Сколько ядовитых врагов съедено в текущей волне.
    public var poisonEatenInWave: Int = 0
    /// Съедено обычных врагов.
    public var eatenNormal: Int = 0
    /// Съедено золотых мышей.
    public var eatenGold: Int = 0
    /// Съедено ядовитых врагов.
    public var eatenPoison: Int = 0
    /// Съедена крыса-босс.
    public var eatenBoss: Int = 0
    /// Очки за убранных врагов с учётом скорости.
    public var enemyScore: Double = 0
    /// Сколько волн пройдено.
    public var wavesCleared: Int = 0
    /// От чего кот погиб; `nil`, пока кот жив.
    public var deathCause: DeathCause?

    public init() {}
}

/**
 Состояние партии целиком.

 Состояние сериализуется в JSON: для диагностики (снимок партии, сравнение с
 веб-версией) и для тестов.
 */
public final class GameState: Codable {
    /// Зерно генератора.
    public var seed: UInt32
    var legacyRoom: RoomId?
    public internal(set) var sceneVersion: Int?
    /// Keys in display order, including targets already found.
    public internal(set) var searchKeys: [String]?
    public internal(set) var previousHintID: Int?
    var stepHits: [CombatHit]?
    public internal(set) var damageSource: DeathCause?
    public internal(set) var routeStart: RoomId?
    public internal(set) var lowestDifficulty: DifficultyId?
    public internal(set) var mixedDifficulty: Bool?
    /// Сложность партии: выбрана до старта и действует всю партию.
    public var difficulty: DifficultyId
    /// Состояние генератора: сохраняется, чтобы партию можно было повторить.
    public var rng: RngState
    /// Игровое время, с.
    public var time: Double
    /// Фаза партии.
    public var phase: Phase
    /// Кот.
    public var cat: CatState
    /// Враги.
    public var enemies: [EnemyState]
    /// Снаряды кота.
    public var projectiles: [ProjectileState]
    /// Предметы.
    public var items: [ItemState]
    /// Сколько вещей найдено в текущей комнате.
    public var roomFound: Int
    public var roomOffer: [String]
    public var roomUpgradeSelected: Bool
    public var itemsByRoom: [RoomId: Int]
    public var roomEnemyScore: Double
    public var hintItemId: Int?
    public var hintStartedAt: Double
    public var lastFindOrHintAt: Double
    /// Волна.
    public var wave: WaveState
    /// Уровни улучшений по идентификатору.
    public var upgrades: [String: Int]
    /// Следующий номер врага.
    public var nextEnemyId: Int
    /// Следующий номер предмета.
    public var nextItemId: Int
    /// Следующий номер снаряда.
    public var nextProjectileId: Int
    /// Статистика.
    public var stats: GameStats

    public init(seed: UInt32, difficulty: DifficultyId) {
        self.seed = seed
        self.difficulty = difficulty
        rng = seed
        time = 0
        phase = .menu
        let maxHealth = difficultyCatHealth(difficulty, CAT.maxHealth)
        let maxHunger = difficultyCatHunger(difficulty, CAT.maxHunger)
        cat = CatState(
            x: SCREEN.catX,
            y: SCREEN.catY,
            age: STAGE_ORDER.all[0],
            health: maxHealth,
            maxHealth: maxHealth,
            hunger: maxHunger,
            maxHunger: maxHunger
        )
        enemies = []
        projectiles = []
        items = []
        roomFound = 0
        roomOffer = []
        roomUpgradeSelected = false
        itemsByRoom = Dictionary(uniqueKeysWithValues: RoomId.allCases.map { ($0, 0) })
        roomEnemyScore = 0
        hintItemId = nil
        hintStartedAt = 0
        lastFindOrHintAt = 0
        wave = WaveState(number: 1, room: .kitchen)
        upgrades = [:]
        nextEnemyId = 1
        nextItemId = 1
        nextProjectileId = 1
        stats = GameStats()
    }
}

/// Генератор партии: его состояние хранится в самой партии.
public func gameRng(_ state: GameState) -> BoundRng {
    BoundRng(
        read: { state.rng },
        write: { next in state.rng = next }
    )
}

/**
 Создаёт начальное состояние партии.

 Сложность входит в состояние и умножает числа кота: запас здоровья и сытости
 считаются сразу по выбранной сложности.
 */
public func createGameState(seed: UInt32, difficulty: DifficultyId = DEFAULT_DIFFICULTY.id) -> GameState {
    GameState(seed: seed, difficulty: difficulty)
}

public enum HitMethod: String, Codable { case bite, ball, laser }

public struct CombatHit: Codable {
    public let method: HitMethod
    public let id: Int
    public let x: Double
    public let y: Double
    public let remaining: Int
}

extension GameState {
    public var hits: [CombatHit] { stepHits ?? [] }

    func register(_ target: EnemyState, method: HitMethod) {
        if stepHits == nil { stepHits = [] }
        stepHits?.append(CombatHit(method: method, id: target.id, x: target.x, y: target.y, remaining: target.hp))
    }
}
