import SpriteKit
import UIKit
import GameCatCore

/**
 Экраны поверх игры: меню настроек и профиля, выбор улучшения, победа,
 поражение.

 Экраны меняют состояние только через `GameController`: сами правила игры они
 не трогают.

 Пиксельные панели и кнопки из веб-версии не переносятся: экраны рисуются
 примитивами SpriteKit в цветах палитры игры.
 */

/// Экран поверх игры: рисуется и принимает нажатия.
protocol ScreenOverlay: SKNode {
    /// Что показать.
    func present(screen: ScreenId, controller: GameController)
    /// Обрабатывает нажатие в логических координатах.
    func handleTap(x: Double, y: Double, controller: GameController) -> Bool
    /// Прямоугольник, который сейчас занят экраном (для затемнения поля).
    var panelRect: LogicalRect { get }
}

/// Слой экранов: показывает один экран поверх игры.
final class Screens: SKNode {
    /// Текущий экран.
    private(set) var current: ScreenId = .none

    /// Открытый экран.
    private var overlay: ScreenOverlayBase?

    /// Показывает экран.
    func show(_ id: ScreenId, controller: GameController) {
        overlay?.removeFromParent()
        overlay = nil
        current = id

        switch id {
        case .none:
            return
        case .settings:
            overlay = SettingsOverlay()
        case .upgrade:
            overlay = UpgradeOverlay()
        case .won, .lost:
            overlay = ResultOverlay()
        }

        guard let overlay else { return }
        addChild(overlay)
        overlay.present(screen: id, controller: controller)
    }

    /// Прямоугольник текущего экрана.
    var panelRect: LogicalRect {
        overlay?.panelRect ?? LogicalRect(x: 0, y: 0, w: 0, h: 0)
    }

    /// Обрабатывает нажатие.
    func handleTap(x: Double, y: Double, controller: GameController) -> Bool {
        guard let overlay else { return false }
        return overlay.handleTap(x: x, y: y, controller: controller)
    }
}

/**
 Общая часть экранов: прямоугольник панели и пересборка содержимого.

 Содержимое каждый раз собирается заново: значения настроек и профиля после
 действия меняются, и экран должен показать новые.
 */
class ScreenOverlayBase: SKNode, ScreenOverlay {
    /// Прямоугольник, который сейчас занят экраном.
    var panelRect: LogicalRect = LogicalRect(x: 0, y: 0, w: 0, h: 0)

    override init() {
        super.init()
    }

    /// Показывает экран: очищает старое содержимое и собирает новое.
    func present(screen: ScreenId, controller: GameController) {
        removeAllChildren()
        build(screen: screen, controller: controller)
    }

    /// Собирает содержимое экрана.
    func build(screen: ScreenId, controller: GameController) {}

    /// Обрабатывает нажатие в логических координатах.
    func handleTap(x: Double, y: Double, controller: GameController) -> Bool { false }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) не поддерживается")
    }
}

/**
 Экран настроек и профиля.

 В меню: сложность, звук, стартовая комната, профиль (открытые комнаты,
 медали, постоянные улучшения) и памятка о врагах. Пока партия идёт, вместо
 кнопки «Начать партию» стоит «Вернуться в бой».
 */
final class SettingsOverlay: ScreenOverlayBase {
    private var confirmingDifficulty = false
    /// Кнопки экрана: прямоугольник и действие.
    private var items: [(rect: LogicalRect, action: (GameController) -> Void)] = []

    override func build(screen: ScreenId, controller: GameController) {
        items = []

        panelRect = LogicalRect(x: 20, y: 40, w: 500, h: 880)
        addChild(makePanel(rect: panelRect, color: ScreenStyle.inkBackground, radius: 16))

        addTitle("GameCat", y: 82)
        addText(
            "Найди 15 спрятанных вещей в каждой комнате!",
            x: 40,
            y: 114,
            size: 14,
            align: .left
        )

        let next = DIFFICULTIES.next(controller.settings.difficulty)
        let nextMedals = min(controller.state.roomMedals, Campaign.medals(next))
        let difficultyTitle = confirmingDifficulty
            ? "Применить «\(DIFFICULTIES.name(next))»? Медали +\(nextMedals)"
            : "Сложность: \(DIFFICULTIES.name(controller.settings.difficulty))"
        addButton(
            rect: LogicalRect(x: 40, y: 140, w: 460, h: 44),
            title: difficultyTitle,
            fontSize: 17
        ) { [weak self] controller in
            guard let self else { return }
            if Self.inRun(controller) && !self.confirmingDifficulty {
                self.confirmingDifficulty = true
            } else {
                self.confirmingDifficulty = false
                controller.cycleDifficulty()
            }
        }

        // Звук: включается и выключается.
        addButton(
            rect: LogicalRect(x: 40, y: 192, w: 460, h: 44),
            title: "Звук: \(controller.settings.sound ? "Вкл" : "Выкл")",
            fontSize: 17
        ) { controller in
            controller.toggleSound()
        }

        // Стартовая комната: только открытые.
        addTitle("Стартовая комната", x: 40, y: 258, size: 16)
        let roomWidth = 150.0
        for (index, room) in RoomId.allCases.enumerated() {
            let opened = controller.profile.isOpened(room)
            let name = ROOM_NAMES.name(room)
            let title = opened ? name : "\(name) закрыта"
            addButton(
                rect: LogicalRect(x: 40 + Double(index) * (roomWidth + 5), y: 276, w: roomWidth, h: 46),
                title: title,
                fontSize: 14,
                enabled: opened
            ) { controller in
                controller.selectStartRoom(room)
            }
        }
        addText(
            "Старт с комнаты: \(ROOM_NAMES.name(controller.startRoom))",
            x: 40,
            y: 336,
            size: 13,
            align: .left
        )

        // Профиль: медали и постоянные улучшения.
        addTitle("Профиль", x: 40, y: 372, size: 16)
        addText("Медали: \(controller.profile.medals)", x: 40, y: 398, size: 15, align: .left)

        let effects = ["health": "+20 к здоровью", "stomach": "+20 к сытости", "paws": "+15% к скорости прыжка",
                       "hide": "−12% урона от укусов", "sense": "Подсказка на 3 с раньше"]
        addText(controller.saveFailed ? "Не удалось сохранить" : "Со следующей партии",
                x: 230, y: 398, size: 14, align: .left)
        for (index, id) in Profile.permanentUpgradeIDs.enumerated() {
            let rowY = 418 + Double(index) * 62
            let level = controller.profile.level(of: id)
            let name = upgradeDef(id)?.name ?? id
            addText(
                "\(name) · ур. \(level)/\(Profile.limit(id))",
                x: 40,
                y: rowY + 10,
                size: 14,
                align: .left
            )

            let maxed = level >= Profile.limit(id)
            if !maxed {
                addText(effects[id] ?? "", x: 40, y: rowY + 32, size: 14, align: .left)
            }
            let price = Profile.price(forLevel: level)
            let title = maxed ? "Максимум" : "Купить · \(price)"
            addButton(
                rect: LogicalRect(x: 380, y: rowY, w: 120, h: 42),
                title: title,
                fontSize: 13,
                enabled: !maxed && controller.profile.canBuy(id)
            ) { controller in
                controller.buyPermanentUpgrade(id: id)
            }
        }

        // Памятка: вместо карточек справки о врагах.
        let memo = addText(
            "Серых и рыжих ешь, зелёных не ешь, светящиеся дают силу",
            x: 40,
            y: 738,
            size: 13,
            align: .left
        )
        memo.numberOfLines = 2
        memo.preferredMaxLayoutWidth = 460

        // Главная кнопка: в бою — вернуться в партию, иначе — начать партию.
        if SettingsOverlay.inRun(controller) {
            addButton(
                rect: LogicalRect(x: 150, y: 800, w: 240, h: 52),
                title: "Вернуться в бой",
                fontSize: 19
            ) { controller in
                controller.closeScreen()
            }
        } else {
            addButton(
                rect: LogicalRect(x: 150, y: 800, w: 240, h: 52),
                title: "Начать партию",
                fontSize: 19
            ) { controller in
                controller.startNewGame()
            }
        }
    }

    override func handleTap(x: Double, y: Double, controller: GameController) -> Bool {
        for item in items where item.rect.contains(x: x, y: y) {
            item.action(controller)
            // Значения настроек и профиля поменялись: экран собираем заново.
            present(screen: .settings, controller: controller)
            return true
        }
        return false
    }

    /// Идёт ли партия: в бою главная кнопка — «Вернуться в бой».
    private static func inRun(_ controller: GameController) -> Bool {
        switch controller.state.phase {
        case .intro, .fight, .upgrade: return true
        case .menu, .won, .lost: return false
        }
    }

    /// Добавляет кнопку и запоминает её прямоугольник для нажатий.
    @discardableResult
    private func addButton(
        rect: LogicalRect,
        title: String,
        fontSize: CGFloat,
        enabled: Bool = true,
        action: @escaping (GameController) -> Void
    ) -> GameButton {
        let button = GameButton(rect: rect, title: title, fontSize: fontSize)
        button.setEnabled(enabled)
        addChild(button)
        if enabled { items.append((rect, action)) }
        return button
    }

    /// Добавляет заголовок.
    private func addTitle(_ text: String, x: Double = 270, y: Double, size: CGFloat = 16) {
        let label = makeLabel(
            text,
            size: size,
            color: ScreenStyle.ink,
            align: x == 270 ? .center : .left,
            fontName: "AvenirNext-Bold"
        )
        placeLabel(label, x: x, y: y)
        addChild(label)
    }

    /// Добавляет подпись.
    @discardableResult
    private func addText(
        _ text: String,
        x: Double,
        y: Double,
        size: CGFloat,
        align: NSTextAlignment
    ) -> SKLabelNode {
        let label = makeLabel(text, size: size, color: ScreenStyle.ink, align: align)
        placeLabel(label, x: x, y: y)
        addChild(label)
        return label
    }
}

/**
 Экран выбора улучшения: три карточки из предложения ядра.

 Выбор карточки передаётся контроллеру: `chooseUpgrade(id:)`.
 */
final class UpgradeOverlay: ScreenOverlayBase {
    /// Карточки: прямоугольник и идентификатор улучшения.
    private var cards: [(rect: LogicalRect, id: String)] = []

    override func build(screen: ScreenId, controller: GameController) {
        cards = []

        panelRect = LogicalRect(x: 20, y: 120, w: 500, h: 720)
        addChild(makePanel(rect: panelRect, color: ScreenStyle.inkBackground, radius: 16))

        let title = makeLabel(
            "Комната пройдена",
            size: 26,
            color: ScreenStyle.ink,
            align: .center,
            fontName: "AvenirNext-Bold"
        )
        placeLabel(title, x: 270, y: 162)
        addChild(title)

        let subtitle = makeLabel("Найдено 15/15 · выбери улучшение", size: 15, color: ScreenStyle.ink, align: .center)
        placeLabel(subtitle, x: 270, y: 196)
        addChild(subtitle)

        if let reward = controller.rewards.last {
            let note = makeLabel(controller.saveFailed ? "Ошибка сохранения" : reward.caption,
                                 size: 16, color: ScreenStyle.ink, align: .center)
            placeLabel(note, x: 270, y: 779)
            addChild(note)
        }
        let offer = controller.state.roomOffer
        for (index, id) in offer.prefix(3).enumerated() {
            let cardRect = LogicalRect(x: 40, y: 230 + Double(index) * 160, w: 460, h: 140)
            let def = upgradeDef(id)
            let level = controller.state.upgrades[id] ?? 0

            addChild(makePanel(rect: cardRect, color: ScreenStyle.cardBackground, radius: 12))

            let name = makeLabel(
                def?.name ?? id,
                size: 19,
                color: ScreenStyle.ink,
                fontName: "AvenirNext-Bold"
            )
            placeLabel(name, x: cardRect.x + 18, y: cardRect.y + 30)
            addChild(name)

            let description = makeLabel(def?.description ?? "", size: 14, color: ScreenStyle.ink)
            description.numberOfLines = 2
            description.preferredMaxLayoutWidth = cardRect.w - 36
            placeLabel(description, x: cardRect.x + 18, y: cardRect.y + 66)
            addChild(description)

            let levelText = makeLabel(
                "Уровень \(level)/\(def?.maxLevel ?? 5)",
                size: 13,
                color: ScreenStyle.ink
            )
            placeLabel(levelText, x: cardRect.x + 18, y: cardRect.y + 110)
            addChild(levelText)

            cards.append((cardRect, id))
        }

        let hint = makeLabel("Нажми на улучшение", size: 13, color: ScreenStyle.ink, align: .center)
        placeLabel(hint, x: 270, y: 726)
        addChild(hint)
    }

    override func handleTap(x: Double, y: Double, controller: GameController) -> Bool {
        for card in cards where card.rect.contains(x: x, y: y) {
            controller.chooseUpgrade(id: card.id)
            return true
        }
        return false
    }
}

/**
 Экран итога партии: победа или поражение.

 Показывает итог по составляющим (`scoreBreakdown`), лучший результат и две
 кнопки: «Ещё раз» и «В меню».
 */
final class ResultOverlay: ScreenOverlayBase {
    /// Кнопки экрана.
    private var items: [(rect: LogicalRect, action: (GameController) -> Void)] = []

    override func build(screen: ScreenId, controller: GameController) {
        items = []

        let won = screen == .won
        panelRect = LogicalRect(x: 20, y: 110, w: 500, h: 660)
        addChild(makePanel(rect: panelRect, color: ScreenStyle.inkBackground, radius: 16))

        let title = makeLabel(
            won ? "Победа!" : "Поражение",
            size: 30,
            color: ScreenStyle.ink,
            align: .center,
            fontName: "AvenirNext-Bold"
        )
        placeLabel(title, x: 270, y: 154)
        addChild(title)

        let progress = roomProgress(controller.state)
        let found = progress.foundInRun
        let subtitleText = won
            ? "Найдено \(found)/\(progress.totalInRun) вещей"
            : "Найдено \(found)/\(progress.totalInRun) · \(waveRoomName(controller.state.wave.number))"
        let subtitle = makeLabel(subtitleText, size: 15, color: ScreenStyle.ink, align: .center)
        placeLabel(subtitle, x: 270, y: 190)
        addChild(subtitle)

        let breakdown = scoreBreakdown(controller.state)
        let total = Int(breakdown.total.rounded())

        let caption = makeLabel("Очки", size: 15, color: ScreenStyle.ink, align: .center)
        placeLabel(caption, x: 270, y: 232)
        addChild(caption)

        let number = makeLabel(
            "\(total)",
            size: 46,
            color: ScreenStyle.ink,
            align: .center,
            fontName: "AvenirNext-Bold"
        )
        placeLabel(number, x: 270, y: 276)
        addChild(number)

        // Разбивка: ровно те составляющие, из которых сложился итог.
        var lines: [(String, Double)] = [
            ("Враги", breakdown.enemies),
            ("Предметы", breakdown.items),
            ("Комнаты", breakdown.waves),
            ("Бонусы", breakdown.bonus),
        ]
        if breakdown.penalty != 0 {
            lines.append(("Штраф за яд", breakdown.penalty))
        }

        for (index, line) in lines.enumerated() {
            let text = makeLabel(
                "\(line.0): \(Int(line.1.rounded()))",
                size: 16,
                color: ScreenStyle.ink
            )
            placeLabel(text, x: 70, y: 330 + Double(index) * 30)
            addChild(text)
        }

        // Рекорд обновляется в момент победы, поэтому «новый» знает сам
        // контроллер: сравнивать счёт с текущим рекордом уже бессмысленно.
        let recordText = controller.isNewRecord ? "Новый рекорд: \(total)" : "Рекорд: \(controller.record)"
        let recordLabel = makeLabel(
            recordText,
            size: 18,
            color: ScreenStyle.ink,
            align: .center,
            fontName: "AvenirNext-Bold"
        )
        placeLabel(recordLabel, x: 270, y: 540)
        addChild(recordLabel)
        let mode = controller.state.mixedDifficulty == true ? "Смешанная" : DIFFICULTIES.name(controller.state.difficulty)
        let route = ROOM_NAMES.name(controller.state.startingRoom)
        let summary = controller.saveFailed ? "Ошибка сохранения" : "Медали за партию +\(controller.rewards.reduce(0) { $0 + $1.medals })"
        let historical = controller.profile.legacyRecord.map { " · Прежний рекорд \($0)" } ?? ""
        for (y, line) in [(492.0, summary), (574.0, "\(route) · \(mode)" + historical)] {
            let label = makeLabel(line, size: 15, color: ScreenStyle.ink, align: .center)
            placeLabel(label, x: 270, y: y)
            addChild(label)
        }

        addButton(
            rect: LogicalRect(x: 45, y: 620, w: 200, h: 54),
            title: "Ещё раз",
            fontSize: 19
        ) { controller in
            controller.startNewGame()
        }

        addButton(
            rect: LogicalRect(x: 295, y: 620, w: 200, h: 54),
            title: "В меню",
            fontSize: 19
        ) { controller in
            controller.openSettings()
        }
    }

    override func handleTap(x: Double, y: Double, controller: GameController) -> Bool {
        for item in items where item.rect.contains(x: x, y: y) {
            item.action(controller)
            return true
        }
        return false
    }

    /// Добавляет кнопку и запоминает её прямоугольник для нажатий.
    @discardableResult
    private func addButton(
        rect: LogicalRect,
        title: String,
        fontSize: CGFloat,
        action: @escaping (GameController) -> Void
    ) -> GameButton {
        let button = GameButton(rect: rect, title: title, fontSize: fontSize)
        addChild(button)
        items.append((rect, action))
        return button
    }
}

/// Цвета экранов: светлая панель, тёмный текст.
private enum ScreenStyle {
    /// Фон панели экрана.
    static var inkBackground: SKColor { SKColor(hex: PALETTE.hud.panel) }

    /// Фон карточки улучшения.
    static var cardBackground: SKColor { SKColor(hex: "#fffaf0") }

    /// Цвет текста на светлой панели.
    static var ink: SKColor { SKColor(hex: PALETTE.hud.text) }
}
