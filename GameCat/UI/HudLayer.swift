import SpriteKit
import UIKit
import GameCatCore

/**
 Шкалы и кнопки боя.

 Геометрия берётся из `HUD` в конфигурации ядра. Пиксельные рамки и панельки из
 веб-версии не переносятся: шкалы рисуются примитивами SpriteKit в цветах
 `PALETTE.hud`.

 Состав шкал: полосы здоровья, сытости и опыта; панель с названием комнаты;
 строка «комната · возраст»; счёт партии; счётчик «Найдено: N/15 · M/45»;
 кнопка паузы; кнопка крика (появляется, когда кот умеет кричать); панель
 клубка (появляется, когда открыт бросок).
 */
final class HudLayer: SKNode {
    /// Нажатие на кнопку паузы.
    var onPause: (() -> Void)?
    /// Нажатие на кнопку крика.
    var onYell: (() -> Void)?

    private let healthBar: BarView
    private let hungerBar: BarView
    private let xpBar: BarView
    private let waveLabel: SKLabelNode
    private let roomPlate: SKShapeNode
    private let roomLabel: SKLabelNode
    private let scorePlate: SKShapeNode
    private let scoreLabel: SKLabelNode
    private let counterLabel: SKLabelNode
    private let statusLabel = makeLabel("", size: 17, color: .white, align: .center, fontName: "AvenirNext-Bold")
    private let statusPlate = makePanel(rect: LogicalRect(x: 50, y: 170, w: 440, h: 30),
                                        color: SKColor(hex: "#2a1f18"), radius: 8)
    private let hintPanel: SKShapeNode
    private let hintLabel: SKLabelNode
    private let pauseButton: GameButton
    private let yellButton: GameButton
    private let ballPanel: SKShapeNode
    private let ballTitle: SKLabelNode
    private let ballCaption: SKLabelNode

    override init() {
        healthBar = BarView(rect: LogicalRect(HUD.health), color: SKColor(hex: PALETTE.hud.health), showsText: true)
        hungerBar = BarView(rect: LogicalRect(HUD.hunger), color: SKColor(hex: PALETTE.hud.hunger), showsText: true)
        xpBar = BarView(rect: LogicalRect(HUD.xp), color: SKColor(hex: PALETTE.hud.xp), showsText: false)

        waveLabel = makeLabel("", size: 20, color: HudLayer.panelText, align: .center, fontName: "AvenirNext-Bold")

        roomLabel = makeLabel("", size: 15, color: HudLayer.panelText)
        roomPlate = SKShapeNode(rect: CGRect(x: 0, y: 0, width: 1, height: 22), cornerRadius: 6)
        roomPlate.fillColor = HudLayer.panelFill
        roomPlate.strokeColor = .clear
        roomPlate.position = .zero

        scoreLabel = makeLabel("", size: 15, color: HudLayer.panelText, align: .right, fontName: "AvenirNext-Bold")
        scorePlate = SKShapeNode(rect: CGRect(x: 0, y: 0, width: 1, height: 22), cornerRadius: 6)
        scorePlate.fillColor = HudLayer.panelFill
        scorePlate.strokeColor = .clear
        scorePlate.position = .zero

        counterLabel = makeLabel("", size: 14, color: HudLayer.panelText)
        hintPanel = makePanel(rect: LogicalRect(HUD.hint), color: HudLayer.panelFill, radius: 8)
        hintLabel = makeLabel("", size: 15, color: HudLayer.panelText, align: .center)

        pauseButton = GameButton(rect: LogicalRect(HUD.pause), title: "Пауза", fontSize: 13)
        yellButton = GameButton(rect: LogicalRect(HUD.yell), title: "Мяу!", fontSize: 17)

        ballPanel = makePanel(rect: LogicalRect(HUD.ball), color: HudLayer.panelFill, radius: 8)
        ballTitle = makeLabel("", size: 15, color: HudLayer.panelText, align: .center, fontName: "AvenirNext-Bold")
        ballCaption = makeLabel("", size: 12, color: HudLayer.panelText, align: .center)

        super.init()

        addChild(statusPlate)
        addChild(statusLabel)
        placeLabel(statusLabel, x: 270, y: 185)
        addChild(healthBar)
        addChild(hungerBar)
        addChild(xpBar)

        addChild(makePanel(rect: LogicalRect(HUD.wave), color: HudLayer.panelFill, radius: 8))
        addChild(waveLabel)
        placeLabel(waveLabel, x: HUD.wave.x + HUD.wave.w / 2, y: HUD.wave.y + HUD.wave.h / 2)

        addChild(roomPlate)
        addChild(roomLabel)

        addChild(scorePlate)
        addChild(scoreLabel)

        addChild(makePanel(rect: LogicalRect(HUD.counter), color: HudLayer.panelFill, radius: 8))
        addChild(counterLabel)
        placeLabel(counterLabel, x: HUD.counter.x + 10, y: HUD.counter.y + HUD.counter.h / 2)

        addChild(hintPanel)
        addChild(hintLabel)
        placeLabel(hintLabel, x: HUD.hint.x + HUD.hint.w / 2, y: HUD.hint.y + HUD.hint.h / 2)

        addChild(pauseButton)
        pauseButton.onTap = { [weak self] in self?.onPause?() }

        addChild(yellButton)
        yellButton.onTap = { [weak self] in self?.onYell?() }

        addChild(ballPanel)
        addChild(ballTitle)
        addChild(ballCaption)

        // До первого обновления состояния показываем только то, что есть всегда.
        hintPanel.isHidden = true
        hintLabel.isHidden = true
        yellButton.isHidden = true
        ballPanel.isHidden = true
        ballTitle.isHidden = true
        ballCaption.isHidden = true

        setBallTexts(ready: false, cooldown: 0)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) не поддерживается")
    }

    /// Обновляет шкалы по состоянию партии.
    func update(state: GameState) {
        let model = hudModel(state: state)

        healthBar.set(ratio: model.health, text: model.healthText)
        hungerBar.set(ratio: model.hunger, text: model.hungerText)
        xpBar.set(ratio: model.xp, text: "")

        waveLabel.text = model.room

        let roomLine = "\(model.room) · \(model.xpText)"
        roomLabel.text = roomLine
        let lineY = HUD.xp.y + HUD.xp.h + 13
        placeLabel(roomLabel, x: HUD.health.x, y: lineY)
        let roomWidth = HudLayer.textWidth(roomLine, size: 15)
        roomPlate.path = CGPath(
            roundedRect: CGRect(
                x: CGFloat(HUD.health.x - 4),
                y: CGFloat(Logical.height) - CGFloat(lineY + 11),
                width: CGFloat(roomWidth + 8),
                height: 22
            ),
            cornerWidth: 6,
            cornerHeight: 6,
            transform: nil
        )

        scoreLabel.text = "Очки: \(model.score)"
        placeLabel(scoreLabel, x: HUD.score.x + HUD.score.w, y: HUD.score.y + HUD.score.h / 2)
        let scoreWidth = HudLayer.textWidth(scoreLabel.text ?? "", size: 15, bold: true)
        scorePlate.path = CGPath(
            roundedRect: CGRect(
                x: CGFloat(HUD.score.x + HUD.score.w - scoreWidth - 8),
                y: CGFloat(Logical.height) - CGFloat(HUD.score.y + HUD.score.h),
                width: CGFloat(scoreWidth + 16),
                height: CGFloat(HUD.score.h)
            ),
            cornerWidth: 6,
            cornerHeight: 6,
            transform: nil
        )

        counterLabel.text = "Найдено: \(model.found)/\(model.total) · \(model.foundInRun)/\(model.totalInRun)"

        hintPanel.isHidden = model.hint.isEmpty
        hintLabel.isHidden = model.hint.isEmpty
        hintLabel.text = model.hint

        // Кнопка крика появляется, когда кот уже может кричать.
        yellButton.isHidden = model.yellLocked
        yellButton.setEnabled(model.yellReady)
        let cooldown = Int(ceil(state.cat.yellCooldown))
        yellButton.setTitle(cooldown > 0 ? "Мяу через \(cooldown) с" : "Мяу!")
        var statuses = state.cat.buffs.filter { $0.until > state.time }.map { buff in
            let name = buff.kind == .haste ? "Разгон" : buff.kind == .full ? "Еда" : "Опыт"
            return "\(name) \(Int(ceil(buff.until - state.time)))"
        }
        if isPoisoned(state) { statuses.insert("Яд \(Int(ceil(state.cat.poisonUntil - state.time)))", at: 0) }
        statusLabel.text = statuses.joined(separator: " · ")
        statusPlate.isHidden = statuses.isEmpty

        // Панель клубка — только когда бросок открыт.
        ballPanel.isHidden = model.ballLocked
        ballTitle.isHidden = model.ballLocked
        ballCaption.isHidden = model.ballLocked
        setBallTexts(ready: model.canBall, cooldown: model.ballCooldown)
    }

    /// Нажата ли кнопка паузы в логической точке.
    func hitPause(x: Double, y: Double) -> Bool {
        LogicalRect(HUD.pause).contains(x: x, y: y)
    }

    /// Нажата ли кнопка крика в логической точке.
    func hitYell(x: Double, y: Double) -> Bool {
        guard !yellButton.isHidden else { return false }
        return LogicalRect(HUD.yell).contains(x: x, y: y)
    }

    /// Подписи панели клубка.
    private func setBallTexts(ready: Bool, cooldown: Double) {
        if !ready && cooldown <= 0 {
            ballTitle.text = "Клубок"
            ballCaption.text = "ожидание"
        } else if ready {
            ballTitle.text = "Клубок готов"
            ballCaption.text = "нажми на далёкого врага"
        } else {
            ballTitle.text = "Клубок: \(Int(ceil(cooldown))) с"
            ballCaption.text = "перезарядка"
        }
        placeLabel(ballTitle, x: HUD.ball.x + HUD.ball.w / 2, y: HUD.ball.y + 13)
        placeLabel(ballCaption, x: HUD.ball.x + HUD.ball.w / 2, y: HUD.ball.y + 34)
    }

    /// Ширина текста в логических точках: нужна для подложек под подписи.
    private static func textWidth(_ text: String, size: CGFloat, bold: Bool = false) -> Double {
        let name = bold ? "AvenirNext-Bold" : "AvenirNext-Medium"
        let font = UIFont(name: name, size: size) ?? UIFont.systemFont(ofSize: size)
        return Double((text as NSString).size(withAttributes: [.font: font]).width)
    }

    /// Цвет текста на тёмных панелях.
    private static var panelText: SKColor { SKColor(hex: PALETTE.hud.panel) }

    /// Цвет тёмных панелей интерфейса.
    private static var panelFill: SKColor { SKColor(hex: "#2a1f18") }
}

extension LogicalRect {
    /// Точка внутри прямоугольника — проверка нажатия по логическим координатам.
    func contains(x: Double, y: Double) -> Bool {
        x >= left && x <= right && y >= top && y <= bottom
    }
}

/**
 Полоска состояния: тёмная дорожка, цветная доля и подпись числа.

 Доля рисуется прямоугольником внутри дорожки: рамки из веб-версии не переносятся.
 */
private final class BarView: SKNode {
    private let rect: LogicalRect
    private let fill: SKShapeNode
    private let label: SKLabelNode

    init(rect: LogicalRect, color: SKColor, showsText: Bool) {
        self.rect = rect

        let track = makePanel(rect: rect, color: SKColor(hex: PALETTE.hud.text), radius: 4)

        fill = SKShapeNode(rect: CGRect(x: 0, y: 0, width: 1, height: 1), cornerRadius: 3)
        fill.fillColor = color
        fill.strokeColor = .clear
        fill.position = .zero

        label = makeLabel("", size: 13, color: .white, fontName: "AvenirNext-Bold")

        super.init()

        addChild(track)
        addChild(fill)
        if showsText { addChild(label) }
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) не поддерживается")
    }

    /// Ставит долю полоски и подпись числа.
    func set(ratio: Double, text: String) {
        let share = min(1, max(0, ratio))
        let width = max(0, (rect.w - 2) * share)
        fill.path = CGPath(
            rect: CGRect(
                x: CGFloat(rect.left + 1),
                y: CGFloat(Logical.height) - CGFloat(rect.bottom - 1),
                width: CGFloat(width),
                height: CGFloat(rect.h - 2)
            ),
            transform: nil
        )
        label.text = text
        placeLabel(label, x: rect.left + 6, y: rect.top + rect.h / 2)
    }
}
