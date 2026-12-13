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

    /// Правила партии, ввод и экраны.
    private let controller = GameController()
    /// Отрисовка кадра.
    private let renderer = FrameRenderer()
    /// Эффекты поверх кадра: укус, урон, крик, лазер, подписи.
    private let effectRenderer = EffectRenderer()
    /// Шкалы и кнопки.
    private let searchList = SearchList(frame: .zero)
    private var lastRoom: RoomId?
    private lazy var hud = HudLayer(controller)
    /// Экраны поверх игры.
    private lazy var screens = Screens(controller)
    /// Автопилот для проверок.
    private let autopilot = Autopilot()
    /// Отладочный сценарий: приложение проверяет само себя.
    private(set) var probe: FrameProbe?
    var createdEffects: Int { effectRenderer.created }
    private var scenario: ScenarioRunner?

    /// Контейнер логического поля: в нём живут все слои.
    private let field = SKCropNode()
    private var suspended = false
    private var loadError: UIButton?

    /// Накопившееся время: сцена делает целое число шагов по 1/60 с.
    private var accumulator: Double = 0
    /// Время последнего кадра.
    private var lastTime: TimeInterval = 0
    /// Какой экран сейчас показан слою экранов.
    private var shownScreen: ScreenId?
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
        view.addSubview(hud)
        view.addSubview(searchList)
        searchList.addAction(UIAction { [weak self] _ in
            guard let self, self.controller.screen == .none else { return }
            self.controller.openSettings()
            self.screens.showGoals()
        }, for: .touchUpInside)
        view.addSubview(screens)
        screens.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        screens.frame = view.bounds

        // Картинки грузятся до первой партии, звук — тоже.
        loadAssets()

        // Отладочный сценарий запускается флагом запуска.
        if let name = ScenarioRunner.scenarioByLaunch() {
            if name == .startup || name == .benchmark { probe = FrameProbe() }
            scenario = ScenarioRunner(scenario: name)
            print("GAMECAT-SCENARIO запуск сценария \(name.rawValue)")
        }
    }

    /// Создаёт слои кадра в порядке снизу вверх.
    private func buildLayers() {
        // Кадр и эффекты рисуют рендереры: свои слои у каждого из них.
        field.addChild(renderer)
        field.addChild(effectRenderer)

        effectRenderer.zPosition = 9
        addChild(field)
    }

    func suspend() {
        guard !suspended else { return }
        suspended = true
        if controller.screen == .none { controller.openSettings() }
        else { controller.checkpoint() }
        screens.sync()
        SoundPlayer.shared.stopAll()
    }

    func resume() {
        accumulator = 0
        lastTime = 0
        suspended = false
    }

    func verifyHUD() -> Bool {
        let state = controller.state
        let age = state.cat.age
        let score = state.stats.enemyScore
        defer {
            state.cat.age = age
            state.stats.enemyScore = score
            hud.update()
        }
        state.stats.enemyScore = 99999
        for stage in CatAge.allCases {
            state.cat.age = stage
            hud.update()
            guard hud.verifyLayout() else { return false }
        }
        return true
    }

    func press(_ id: String) -> Bool {
        if id == "pause", controller.screen == .none { hud.pressPause(); return true }
        return screens.press(id)
    }

    /// При отсутствии критичных ресурсов игра не принимает касания и не запускает партию.
    private func loadAssets(missing: String? = nil) {
        guard let view else { return }
        do {
            if !AssetLibrary.shared.isLoaded || missing != nil || loadError != nil {
                _ = try AssetLibrary.install(missing: missing)
            }
            loadError?.removeFromSuperview()
            loadError = nil
            SoundPlayer.shared.prepare()
            layoutField()
            screens.sync()
        } catch {
            guard loadError == nil else { return }
            let retry = UIButton(type: .system)
            retry.frame = view.bounds
            retry.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            retry.backgroundColor = GameStyle.paper
            retry.setTitleColor(GameStyle.ink, for: .normal)
            retry.titleLabel?.numberOfLines = 0
            retry.titleLabel?.textAlignment = .center
            retry.titleLabel?.font = .preferredFont(forTextStyle: .headline)
            retry.accessibilityIdentifier = "assets.retry"
            retry.setTitle("Не удалось загрузить комнату.\nНажмите, чтобы повторить", for: .normal)
            retry.addAction(UIAction { [weak self] _ in self?.loadAssets() }, for: .touchUpInside)
            view.addSubview(retry)
            loadError = retry
        }
    }

    /// QA проверяет, что после сбоя действует именно кнопка повторной загрузки.
    func verifyResourceRetry() -> Bool {
        guard ScenarioRunner.scenarioByLaunch() == .resources else { return false }
        let previous = AssetLibrary.shared
        loadAssets(missing: "floor")
        guard previous === AssetLibrary.shared, let retry = loadError,
              retry.superview === view, retry.isEnabled else { return false }
        retry.sendActions(for: .touchUpInside)
        return loadError == nil && retry.superview == nil && previous !== AssetLibrary.shared
    }

    // MARK: - Размер и координаты

    override func didChangeSize(_ size: CGSize) {
        super.didChangeSize(size)
        layoutField()
    }

    /// Вписывает логическое поле в сцену и центрирует его.
    func layoutField() {
        guard size.width > 0, size.height > 0 else { return }
        guard let view else { return }
        let top = view.safeAreaInsets.top
        let bottom = view.safeAreaInsets.bottom
        let hudHeight: CGFloat = 100
        let live = controller.screen == .none
        let layered = controller.state.artwork != nil || controller.state.phase == .menu
        let listHeight: CGFloat = size.height > 750 ? 150 : 128
        let free = max(1, size.height - top - bottom - hudHeight - listHeight)
        let contentHeight: CGFloat = layered ? 768 : 960
        let crop = SKSpriteNode(color: .white, size: CGSize(width: Logical.width, height: contentHeight))
        crop.anchorPoint = .zero
        field.maskNode = crop
        let scale = min(size.width / Logical.width, free / contentHeight)
        let margin = max(0, free - contentHeight * scale) / 2
        hud.frame = CGRect(x: 0, y: top + margin, width: size.width, height: hudHeight)
        searchList.frame = CGRect(x: 0, y: size.height - bottom - margin - listHeight,
                                  width: size.width, height: listHeight)
        fieldScale = scale
        field.setScale(scale)
        field.position = CGPoint(x: (size.width - Logical.width * scale) / 2, y: bottom + listHeight + margin)
        if !live && controller.state.phase == .menu {
            let fill = max(size.width / Logical.width, size.height / contentHeight)
            field.setScale(fill)
            field.position = CGPoint(x: (size.width - Logical.width * fill)/2, y: (size.height-contentHeight*fill)/2)
        }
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
        if loadError != nil || suspended || scenario?.holdingFrame == true { return }
        let delta = lastTime == 0 ? 0 : min(0.25, currentTime - lastTime)
        lastTime = currentTime

        // Правила идут целыми шагами по 1/60 с.
        accumulator += delta
        while accumulator >= GameController.step {
            controller.step(dt: GameController.step)
            accumulator -= GameController.step
        }

        if controller.screen != shownScreen {
            // Системные кнопки UIKit работают и при редких кадрах в статичном меню.
            view?.preferredFramesPerSecond = controller.screen == .none ? 60 : 15
        }
        if controller.screen != shownScreen || lastRoom != controller.state.wave.room {
            layoutField()
            lastRoom = controller.state.wave.room
        }
        if controller.screen == .none || controller.screen != shownScreen {
            let state = controller.state
            let quiet = controller.settings.quietEffects == true || UIAccessibility.isReduceMotionEnabled
            renderer.draw(state: state, effects: controller.effects, time: state.time)
            let effects = controller.screen == .none && !quiet ? controller.effects : []
            effectRenderer.draw(effects: effects, time: state.time, state: state)
            hud.isHidden = controller.screen != .none
            searchList.isHidden = hud.isHidden
            if !hud.isHidden { hud.update(); searchList.update(controller) }
        }
        shownScreen = controller.screen
        screens.sync()

        // Автопилот: сам нажимает на врагов и вещи.
        autopilot.update(controller: controller, dt: delta)

        // Отладочный сценарий: проверки на настоящем интерфейсе.
        probe?.frame(in: self)
        scenario?.update(controller: controller, dt: delta, scene: self)
    }

    /// Нажатие в логических координатах: тот же путь, что и касание игрока.
    func tap(logicalX x: Double, logicalY y: Double) {
        guard !suspended, controller.screen == .none else { return }
        controller.tap(x: x, y: y)
    }

    /// Включает или выключает автопилот.
    func setAutopilot(_ enabled: Bool) {
        autopilot.isEnabled = enabled
    }

    // MARK: - Касания

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !suspended, let touch = touches.first else { return }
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
