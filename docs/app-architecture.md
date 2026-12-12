# Архитектура приложения: `GameCat` (iOS)

Документ описывает экранный слой iOS-версии. Ядро правил — в пакете
`GameCatCore` (`Sources/GameCatCore`), оно ничего не знает о картинках.

## Каталоги

| Каталог | Что лежит |
|---|---|
| `GameCat/App` | Точка входа, `AppDelegate`, `SceneDelegate` |
| `GameCat/Game` | Игровой контроллер: цикл, ввод, события, автопилот |
| `GameCat/Scene` | Сцена SpriteKit, загрузчик картинок, логические размеры |
| `GameCat/UI` | Шкалы, экраны, кнопки, общие примитивы |
| `GameCat/Render` | Отрисовка кадра: комната, враги, вещи, кот, эффекты |
| `GameCat/Storage` | Настройки, рекорд, профиль |
| `GameCat/Audio` | Проигрыватель звуков |

## Координаты

- Игровое поле — 540 × 960 логических точек, как в веб-версии.
- В ядре и в игровом слое начало координат сверху слева, `y` растёт вниз.
- SpriteKit начинает координаты снизу слева. Перевод:
  `sceneY = Logical.height - logicalY`.
- Арт нарисован на сетке 270 × 480, поэтому спрайты в сцене вдвое больше:
  размер и опорную точку из манифеста умножаем на `2`
  (`AssetLibrary.shared.scale`).

## Слои кадра (снизу вверх)

Слои кадра держит `FrameRenderer`, эффекты — `EffectRenderer`, шкалы и экраны —
сцена.

| Слой | Что лежит |
|---|---|
| `roomLayer` | фон комнаты |
| `targetLayer` | прицел клубка на дальних врагах и метка первой волны |
| `enemyLayer` | враги |
| `projectileLayer` | летящий клубок |
| `furnitureLayer` | мебель поверх врагов: та же картинка комнаты, обрезанная по прямоугольникам `FURNITURE` из конфигурации |
| `itemLayer` | находки на мебели |
| `catLayer` | кот |
| `attackerLayer` | враги, которые сейчас кусают кота (поверх кота) |

Порядок задан `zPosition` слоёв: у сцены включён `ignoresSiblingOrder`, и слои
с одинаковым `zPosition` SpriteKit переставляет как попало — без явных значений
кот и находки уезжали под фон комнаты (Д15 в `docs/decisions.md`).

Поверх кадра: `effectRenderer` (эффекты), `hudLayer` (шкалы и кнопки),
`screenLayer` (экраны поверх всего).

## Общие примитивы (`GameCat/UI/UIPrimitives.swift`)

```swift
/// Цвет из палитры: `#rrggbb` → SKColor.
extension SKColor {
    convenience init(hex: String)
}

/// Прямоугольник в логических координатах (y сверху вниз).
struct LogicalRect {
    var x: Double
    var y: Double
    var w: Double
    var h: Double
}

/// Кнопка: скруглённый прямоугольник с подписью и действием.
final class GameButton: SKNode {
    init(rect: LogicalRect, title: String, color: SKColor, fontSize: CGFloat)
    var onTap: (() -> Void)?
    func setEnabled(_ enabled: Bool)
    func setTitle(_ title: String)
}

/// Панель: скруглённый прямоугольник без подписи.
func makePanel(rect: LogicalRect, color: SKColor, radius: CGFloat) -> SKShapeNode

/// Подпись.
func makeLabel(_ text: String, size: CGFloat, color: SKColor, align: NSTextAlignment) -> SKLabelNode
```

Все примитивы принимают логические координаты и сами переводят их в сцену.

## Игровой контроллер (`GameCat/Game/GameController.swift`)

```swift
final class GameController {
    /// Состояние партии.
    private(set) var state: GameState
    /// Активные эффекты.
    private(set) var effects: [Effect]
    /// Открытый экран.
    private(set) var screen: ScreenId
    /// Настройки игрока.
    private(set) var settings: GameSettings
    /// Профиль игрока.
    private(set) var profile: Profile
    /// Лучший результат.
    private(set) var record: Int
    /// Побит ли рекорд в последней партии.
    private(set) var isNewRecord: Bool

    /// Шаг симуляции, с.
    static let step: Double = 1.0 / 60.0

    /// Начинает партию.
    func start(difficulty: DifficultyId, room: RoomId, seed: UInt32)
    /// Шаг игры: правила, события, звук, эффекты.
    func step(dt: Double)
    /// Нажатие игрока в логических координатах.
    func tap(x: Double, y: Double)
    /// Автопилот: сам нажимает на врагов и вещи.
    func autopilotTap()
}
```

Правила:

- Шаг всегда `1/60` с. Сцена копит время и вызывает `step(dt:)` нужное число раз.
- Перед каждым шагом берётся снимок состояния, после шага сравниваются снимок и
  состояние — получаются события (`bite`, `hurt`, `pickup`, `win`, …).
  События идут в звук и в эффекты.
- Нажатие разбирается по порядку: кнопки шкал (пауза, крик), затем враг или
  вещь под точкой (`targetAt`), затем кот. Промах по пустому полу ничего не
  делает. Нажатие по коту — это крик, как в веб-версии.
- Улучшение выбирается на экране: когда `state.phase == .upgrade`, игра
  показывает три карточки и ждёт выбора.

## Экраны (`GameCat/UI/Screens.swift`)

```swift
/// Экран поверх игры: рисуется и принимает нажатия.
protocol ScreenOverlay: SKNode {
    /// Что показать.
    func present(screen: ScreenId, controller: GameController)
    /// Обрабатывает нажатие в логических координатах.
    func handleTap(x: Double, y: Double, controller: GameController) -> Bool
    /// Прямоугольник, который сейчас занят экраном (для затемнения поля).
    var panelRect: LogicalRect { get }
}

final class Screens: SKNode {
    /// Текущий экран.
    private(set) var current: ScreenId = .none
    /// Показывает экран.
    func show(_ id: ScreenId, controller: GameController)
    /// Прямоугольник текущего экрана.
    var panelRect: LogicalRect { get }
    /// Обрабатывает нажатие.
    func handleTap(x: Double, y: Double, controller: GameController) -> Bool
}
```

Правила экранов:

- `settings` — меню: сложность, звук, профиль (открытые комнаты, медали,
  постоянные улучшения), памятка «Серых и рыжих ешь, зелёных не ешь,
  светящиеся дают силу», выбор комнаты на старт и кнопка «Начать партию».
  Из боя открывается тот же экран, но с кнопкой «Вернуться в бой».
- `upgrade` — три карточки улучшения из `state.roomOffer`.
- `won` / `lost` — итог партии: счёт по составляющим, рекорд, кнопки
  «Ещё раз» и «В меню».

Экраны меняют состояние через `GameController`: `controller.chooseUpgrade(id:)`,
`controller.startNewGame()`, `controller.openSettings()`, `controller.closeScreen()`,
`controller.toggleSound()`, `controller.cycleDifficulty()`, `controller.buyPermanentUpgrade(id:)`,
`controller.startRoom` (свойство).

## Шкалы (`GameCat/UI/HudLayer.swift`)

```swift
final class HudLayer: SKNode {
    /// Обновляет шкалы по состоянию партии.
    func update(state: GameState)
    /// Нажата ли кнопка паузы в логической точке.
    func hitPause(x: Double, y: Double) -> Bool
    /// Нажата ли кнопка крика в логической точке.
    func hitYell(x: Double, y: Double) -> Bool
    /// Нажатие на кнопку паузы.
    var onPause: (() -> Void)?
    /// Нажатие на кнопку крика.
    var onYell: (() -> Void)?
}
```

Геометрия берётся из `HUD` в конфигурации ядра. Пиксельные панели и рамки из
веб-версии не переносятся: шкалы рисуются примитивами SpriteKit в цветах
`PALETTE.hud`.

Состав шкал:

- полосы здоровья, сытости, опыта;
- панель с названием комнаты;
- строка «комната · возраст»;
- счёт партии;
- счётчик волны «Найдено: N/15 · M/45»;
- кнопка паузы;
- кнопка крика (появляется, когда кот умеет кричать);
- панель клубка (появляется, когда открыт бросок).

## Отрисовка кадра (`GameCat/Render/FrameRenderer.swift`)

```swift
final class FrameRenderer {
    /// Рисует кадр по состоянию партии.
    func draw(state: GameState, effects: [Effect], time: Double)
    /// Показывает подсветку находки (подсказка последних вещей).
    var highlightedItemId: Int?
}
```

Порядок и правила — как в веб-версии (`src/game/render.ts`): комната, прицелы,
враги, клубок, мебель, вещи, кот, кусающие враги, эффекты.

Позы кота (`CatPose`) и состояния врага (`active`/`stunned`) берутся из
`AssetLibrary`.

## Эффекты (`GameCat/Render/EffectRenderer.swift`)

Сроки эффектов — `EFFECTS` из конфигурации. Виды: укус, промах, яд, смена
возраста, смена комнаты, крик, лазер, урон, подбор, бафф.

## Звук (`GameCat/Audio/SoundPlayer.swift`)

События ядра превращаются в звуки один-в-один: `bite` → `bite`, `hurt` →
`hurt`, `pickup` → `pickup`, `pounce` → `pounce`, `throw` → `throw`,
`yell` → `yell`, `laser` → `laser`, `waveEnd` → `waveEnd`, `win` → `win`,
`lose` → `lose`, `buff` → `buff`, `poison` → `poison`.

## Автопилот

В отладочной сборке сцена сама нажимает на врагов и вещи — так же, как
`scripts/game-play.mjs` в браузере. Автопилот использует `botActions` из ядра.

## Сценарии (`GameCat/Game/ScenarioRunner.swift`)

Сценарий — список действий над настоящим интерфейсом: подождать, нажать в
логической точке, проверить состояние партии. Отчёт пишется в
`Documents/scenario-results.txt` контейнера приложения.

Сценарии:

| Сценарий | Что проверяет |
|---|---|
| `menu` | меню настроек, смена сложности, переключение звука, выбор комнаты, старт партии |
| `fullGame` | партия под автопилотом: 45 вещей, три комнаты, экран итога, счёт |
| `pause` | пауза, «Вернуться в бой», смена сложности на ходу |
| `profile` | покупка постоянного улучшения за медали |
| `lockedRoom` | закрытые комнаты и границы уровней улучшений |
| `restart` | кнопка «Ещё раз» на экране итога |
| `defeat` | экран поражения и «Ещё раз» после него |
| `shotBattle`, `shotUpgrade`, `shotVictory`, `shotDefeat` | доводят игру до состояния и держат его, пока снимается снимок |

Флаги запуска:

- `-scenario имя` — сценарий;
- `-seed N` — зерно партии, чтобы проверка повторялась;
- `-autopilot`, `-autopilot-strategy careful|human|passive` — автопилот без
  сценария.

Два хука контроллера существуют только для сценариев: `grantMedals(_:)` и
`exhaustCat()` — до покупки улучшения и до экрана поражения иначе не дойти.
