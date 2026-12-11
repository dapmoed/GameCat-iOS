/**
 Сложности партии: множители чисел. Бэклог B3, разделы дизайна 6.1 и 6.8.

 Сложность выбирается до старта партии и действует всю партию. Все числа
 собраны в одной таблице, чтобы их можно было крутить, не трогая правила.

 Множители умножаются на базовые числа:
   - враги: число врагов в волне и их скорость;
   - кот: запас здоровья и запас сытости;
   - урон: урон от укуса;

 Числа подобраны прогоном бота: лёгкая сложность поднимает долю побед, сложная
 опускает. Подробности — в отчёте по бэклогу B3.
 */

/// Идентификатор сложности.
public enum DifficultyId: String, CaseIterable, Sendable, Codable {
    case easy
    case normal
    case hard
}

/// Множители одной сложности.
public struct DifficultyDef: Sendable {
    /// Идентификатор сложности.
    public let id: DifficultyId
    /// Название для интерфейса.
    public let name: String
    /// Чем сложность отличается: одна строка для подсказки.
    public let description: String
    /// Множитель числа врагов в волне.
    public let enemyCount: Double
    /// Множитель скорости врагов.
    public let enemySpeed: Double
    /// Множитель запаса здоровья кота.
    public let catHealth: Double
    /// Множитель запаса сытости кота.
    public let catHunger: Double
    /// Множитель урона от укуса.
    public let biteDamage: Double

    public init(
        id: DifficultyId,
        name: String,
        description: String,
        enemyCount: Double,
        enemySpeed: Double,
        catHealth: Double,
        catHunger: Double,
        biteDamage: Double
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.enemyCount = enemyCount
        self.enemySpeed = enemySpeed
        self.catHealth = catHealth
        self.catHunger = catHunger
        self.biteDamage = biteDamage
    }
}

/**
 Все сложности.

 Обычная сложность — нынешние числа игры: у неё все множители равны единице,
 поэтому партия на ней не отличается от прежней.
 */
public enum DIFFICULTIES {
    /// Все сложности в порядке меню.
    public static let all: [DifficultyDef] = [
        DifficultyDef(
            id: .easy,
            name: "Лёгкая",
            description: "Врагов меньше, кот крепче, кусают слабее",
            enemyCount: 0.85,
            enemySpeed: 0.85,
            catHealth: 1.3,
            catHunger: 1.2,
            biteDamage: 0.7
        ),
        DifficultyDef(
            id: .normal,
            name: "Обычная",
            description: "Нынешние числа игры",
            enemyCount: 1,
            enemySpeed: 1,
            catHealth: 1,
            catHunger: 1,
            biteDamage: 1
        ),
        DifficultyDef(
            id: .hard,
            name: "Сложная",
            description: "Врагов больше, кот слабее, кусают сильнее",
            enemyCount: 1.15,
            enemySpeed: 1.15,
            catHealth: 0.8,
            catHunger: 1,
            biteDamage: 1.3
        ),
    ]

    /// Сложности по порядку переключения в меню.
    public static let order: [DifficultyId] = [.easy, .normal, .hard]

    /// Сложность по умолчанию: обычная.
    public static let defaultId: DifficultyId = .normal

    /**
     Таблица сложности по её идентификатору.

     Неизвестный идентификатор даёт обычную сложность: числа партии не ломаются.

     - Parameter id: идентификатор сложности.
     */
    public static func def(_ id: DifficultyId) -> DifficultyDef {
        all.first { $0.id == id } ?? all[1]
    }

    /**
     Следующая сложность по кругу: лёгкая → обычная → сложная → лёгкая.

     - Parameter id: текущая сложность.
     */
    public static func next(_ id: DifficultyId) -> DifficultyId {
        let index = order.firstIndex(of: id) ?? 0
        return order[(index + 1) % order.count]
    }

    /// Название сложности для интерфейса.
    public static func name(_ id: DifficultyId) -> String {
        def(id).name
    }
}

/// Сложности по порядку переключения в меню.
///
/// Контракт сводит `DIFFICULTY_ORDER` к `DIFFICULTIES`; здесь таблица продублирована
/// под именем из контракта, чтобы имя `DIFFICULTY_ORDER` осталось публичным API.
public enum DIFFICULTY_ORDER {
    /// Сложности по порядку переключения в меню.
    public static let all: [DifficultyId] = DIFFICULTIES.order
}

/// Сложность по умолчанию: обычная.
///
/// Контракт сводит `DEFAULT_DIFFICULTY` к `DIFFICULTIES`; здесь значение продублировано
/// под именем из контракта.
public enum DEFAULT_DIFFICULTY {
    /// Идентификатор сложности по умолчанию.
    public static let id: DifficultyId = DIFFICULTIES.defaultId
}
