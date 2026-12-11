import SpriteKit
import UIKit
import GameCatCore

/**
 Игровая сцена SpriteKit: слои, цикл, касания.

 Поле — 540 × 960 логических точек, как в веб-версии. Сцена вписывает поле в
 экран (`scaleMode = .resizeFill`, поле лежит в контейнере, который масштабируется
 и центрируется), а касания переводит обратно в логические координаты.

 Слои кадра создаются снизу вверх, как в `docs/app-architecture.md`:
 комната, прицелы, враги, клубок, мебель, вещи, кот, кусающие враги, эффекты,
 шкалы, экраны.
 */
final class GameScene: SKScene {
    /// Логический размер поля, px.
    static let logicalSize = CGSize(width: 540, height: 960)

    /// Полоса вокруг поля, где нажатие ещё считается нажатием на игру, px.
    private static let edgeBand: Double = 14

    /// Слои кадра снизу вверх: без шкал и экранов.
    private static let frameLayers = [
        "roomLayer",
        "targetLayer",
        "enemyLayer",
        "projectileLayer",
        "furnitureLayer",
        "itemLayer",
        "catLayer",
        "attackerLayer",
        "effectLayer",
    ]

    /// Правила партии, ввод и экраны.
    private let controller = GameController()
    /// Отрисовка кадра.
    private let renderer = FrameRenderer()
    /// Шкалы и кнопки.
    private let hud = HudLayer()
    /// Экраны поверх игры.
    private let screens = Screens()
    /// Автопилот для проверок.
    private let autopilot = Autopilot()
    /// Отладочный сценарий: приложение проверяет само себя.
    private var scenario: ScenarioRunner?

    /// Контейнер логического поля: в нём живут все слои.
    private let field = SKNode()
    /// Затемнение поля под экраном.
    private let dim = SKShapeNode()

    /// Накопившееся время: сцена делает целое число шагов по 1/60 с.
    private var accumulator: Double = 0
    /// Время последнего кадра.
    private var lastTime: TimeInterval = 0
    /// Какой экран сейчас показан слою экранов.
    private var shownScreen: ScreenId = .none
    /// Масштаб поля в сцене.
    private var fieldScale: CGFloat = 1
    /// Смещение поля в сцене.
    private var fieldOffset: CGPoint = .zero

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) не поддерживается")
    }

    override init(size: CGSize) {
        super.init(size: size)
    }

    override func didMove(to view: SKView) {
        backgroundColor = SKColor(hex: "#221a17")
        // Поле вписывается в экран: сцена растягивается под экран, а поле
        // масштабируется внутри неё.
        scaleMode = .resizeFill
        // Начало координат — левый нижний угол: логические координаты поля
        // совпадают с координатами сцены.
        anchorPoint = .zero
        view.ignoresSiblingOrder = true

        buildLayers()
        buildDim()
        wireHud()

        // Картинки грузятся до первой партии, звук — тоже.
        loadAssets()
        SoundPlayer.shared.prepare()

        layoutField()

        // Игра открывается меню настроек: партия начинается по кнопке.
        controller.openSettings()

        // Отладочный сценарий запускается флагом запуска.
        if let name = ScenarioRunner.scenarioByLaunch() {
            scenario = ScenarioRunner(scenario: name)
            print("GAMECAT-SCENARIO запуск сценария \(name.rawValue)")
        }
    }

    /// Создаёт слои кадра в порядке снизу вверх.
    private func buildLayers() {
        for name in GameScene.frameLayers {
            let layer = SKNode()
            layer.name = name
            field.addChild(layer)
        }
        // Рендерер рисует кадр: если он узел сцены, он лежит над слоями.
        if let node = renderer as Any as? SKNode {
            field.addChild(node)
        }

        let hudLayer = SKNode()
        hudLayer.name = "hudLayer"
        let screenLayer = SKNode()
        screenLayer.name = "screenLayer"
        field.addChild(hudLayer)
        field.addChild(screenLayer)
        hudLayer.addChild(hud)
        screenLayer.addChild(dim)
        screenLayer.addChild(screens)

        // Порядок слоёв задаём явно: `ignoresSiblingOrder` оставляет сортировку
        // по zPosition, и без неё экран может оказаться под картинкой комнаты.
        renderer.zPosition = 0
        hudLayer.zPosition = 10
        dim.zPosition = 15
        screenLayer.zPosition = 20
        // Экран должен лежать поверх затемнения, иначе панель темнеет вместе
        // с полем.
        screens.zPosition = 20

        addChild(field)
    }

    /// Затемнение поля под экраном.
    private func buildDim() {
        // Путь рисуется от начала координат узла, поэтому прямоугольник
        // поля смещён в минус: узел стоит в центре поля.
        dim.path = CGPath(
            rect: CGRect(
                x: -CGFloat(Logical.width) / 2,
                y: -CGFloat(Logical.height) / 2,
                width: CGFloat(Logical.width),
                height: CGFloat(Logical.height)
            ),
            transform: nil
        )
        dim.fillColor = SKColor.black.withAlphaComponent(0.55)
        dim.strokeColor = .clear
        dim.position = CGPoint(x: CGFloat(Logical.width) / 2, y: CGFloat(Logical.height) / 2)
        dim.isHidden = true
    }

    /// Кнопки шкал ведут в те же действия, что и нажатия в поле.
    private func wireHud() {
        hud.onPause = { [controller] in controller.openSettings() }
        hud.onYell = { [controller] in controller.yell() }
    }

    /// Загружает пакет картинок: до первой партии он нужен всегда.
    private func loadAssets() {
        guard !AssetLibrary.shared.isLoaded else { return }
        do {
            _ = try AssetLibrary.shared.load()
        } catch {
            print("GameCat: пакет картинок не загрузился: \(error)")
        }
    }

    // MARK: - Размер и координаты

    override func didChangeSize(_ size: CGSize) {
        super.didChangeSize(size)
        layoutField()
    }

    /// Вписывает логическое поле в сцену и центрирует его.
    private func layoutField() {
        guard size.width > 0, size.height > 0 else { return }
        let scale = min(size.width / CGFloat(Logical.width), size.height / CGFloat(Logical.height))
        fieldScale = scale
        field.setScale(scale)
        field.position = CGPoint(
            x: (size.width - CGFloat(Logical.width) * scale) / 2,
            y: (size.height - CGFloat(Logical.height) * scale) / 2
        )
        fieldOffset = field.position
    }

    /// Переводит точку сцены в логические координаты поля.
    private func logicalPoint(_ location: CGPoint) -> CGPoint {
        let x = (location.x - fieldOffset.x) / fieldScale
        let y = (location.y - fieldOffset.y) / fieldScale
        return CGPoint(x: x, y: CGFloat(Logical.height) - y)
    }

    // MARK: - Цикл

    override func update(_ currentTime: TimeInterval) {
        let delta = lastTime == 0 ? 0 : min(0.25, currentTime - lastTime)
        lastTime = currentTime

        // Правила идут целыми шагами по 1/60 с.
        accumulator += delta
        while accumulator >= GameController.step {
            controller.step(dt: GameController.step)
            accumulator -= GameController.step
        }

        // Кадр: комната, враги, вещи, кот, эффекты.
        renderer.draw(state: controller.state, effects: controller.effects, time: controller.state.time)
        renderer.highlightedItemId = controller.state.hintItemId

        // Шкалы.
        hud.update(state: controller.state)

        // Экран: показываем, когда контроллер его сменил.
        if controller.screen != shownScreen {
            shownScreen = controller.screen
            screens.show(shownScreen, controller: controller)
            dim.isHidden = shownScreen == .none
            // В меню шкал нет: окно настроек — модальное.
            hud.isHidden = shownScreen == .settings
        }

        // Автопилот: сам нажимает на врагов и вещи.
        autopilot.update(controller: controller, dt: delta)

        // Отладочный сценарий: проверки на настоящем интерфейсе.
        scenario?.update(controller: controller, dt: delta, scene: self)
    }

    /// Нажатие в логических координатах: тот же путь, что и касание игрока.
    func tap(logicalX x: Double, logicalY y: Double) {
        // Экран поверх поля: нажатия уходят в панель.
        if screens.current != .none {
            _ = screens.handleTap(x: x, y: y, controller: controller)
            return
        }

        // Кнопки шкал: пауза и крик.
        if hud.hitPause(x: x, y: y) {
            hud.onPause?()
            return
        }
        if hud.hitYell(x: x, y: y) {
            hud.onYell?()
            return
        }

        // Поле: враг, вещь или пустое место.
        controller.tap(x: x, y: y)
    }

    /// Включает или выключает автопилот.
    func setAutopilot(_ enabled: Bool) {
        autopilot.isEnabled = enabled
    }

    // MARK: - Касания

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let point = logicalPoint(touch.location(in: self))

        // Полоса вокруг поля: враг появляется ровно на краю, и нажатие в крайний
        // пиксель не должно уходить мимо игры.
        guard point.x >= -GameScene.edgeBand,
              point.x <= CGFloat(Logical.width) + GameScene.edgeBand,
              point.y >= -GameScene.edgeBand,
              point.y <= CGFloat(Logical.height) + GameScene.edgeBand
        else { return }

        let x = Double(min(max(point.x, 0), CGFloat(Logical.width)))
        let y = Double(min(max(point.y, 0), CGFloat(Logical.height)))

        // Дальше — тот же путь, что и у отладочных сценариев.
        tap(logicalX: x, logicalY: y)
    }
}
