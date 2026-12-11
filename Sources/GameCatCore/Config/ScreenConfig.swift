/// Экран и точка старта кота. Раздел дизайна 6.1, 6.4.

/// Экран и точка старта кота.
public enum SCREEN {
    /// Логическая ширина, px.
    public static let width: Double = 540
    /// Логическая высота, px.
    public static let height: Double = 960
    /// Кот в покое сидит в центре.
    public static let catX: Double = 270
    public static let catY: Double = 480
    /// Радиус, в котором враги считаются «у кота» и кусают, px.
    public static let biteRadius: Double = 48
    /// Радиус нажатия вокруг спрайта вещи, логические px.
    public static let itemHitRadius: Double = 30
    /// Тайминг блика в галерее исходных спрайтов.
    public static let itemGlintEvery: Int = 3
    public static let itemGlintDuration: Double = 0.3
}

/// Раскладка шкал и кнопок на экране. Раздел дизайна 6.8.
///
/// Прямоугольники HUD по форме совпадают с `FurnitureRect`, поэтому отдельной
/// структуры для них не заводим.
public enum HUD {
    /// Высота верхней панели, px.
    public static let height: Double = 104
    /// Полоска здоровья.
    public static let health = FurnitureRect(x: 16, y: 18, w: 238, h: 18)
    /// Полоска сытости.
    public static let hunger = FurnitureRect(x: 16, y: 42, w: 238, h: 18)
    /// Полоска опыта.
    public static let xp = FurnitureRect(x: 16, y: 66, w: 238, h: 10)
    /// Кнопка крика.
    public static let yell = FurnitureRect(x: 300, y: 54, w: 158, h: 42)
    /// Панель клубка: готова ли способность.
    public static let ball = FurnitureRect(x: 300, y: 104, w: 158, h: 42)
    /// Кнопка паузы.
    public static let pause = FurnitureRect(x: 470, y: 12, w: 54, h: 34)
    /// Место номера волны.
    public static let wave = FurnitureRect(x: 300, y: 12, w: 158, h: 34)
    /// Панель счёта врагов в волне.
    public static let counter = FurnitureRect(x: 16, y: 100, w: 238, h: 24)
    /// Счёт партии в бою: справа в ряду комнаты и возраста.
    public static let score = FurnitureRect(x: 300, y: 78, w: 224, h: 22)
    /// Место подсказки игроку.
    public static let hint = FurnitureRect(x: 16, y: 132, w: 238, h: 30)
}
