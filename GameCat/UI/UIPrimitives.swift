import SpriteKit
import UIKit
import GameCatCore

/**
 Общие примитивы интерфейса.

 Пиксельные панельки и рамки шкал из веб-версии не переносятся: интерфейс
 iOS-версии рисуется примитивами SpriteKit в цветах палитры игры.

 Все примитивы принимают логические координаты (начало сверху слева, `y` вниз)
 и сами переводят их в координаты сцены.
 */

/// Прямоугольник в логических координатах.
struct LogicalRect {
    var x: Double
    var y: Double
    var w: Double
    var h: Double

    init(x: Double, y: Double, w: Double, h: Double) {
        self.x = x
        self.y = y
        self.w = w
        self.h = h
    }

    /// Прямоугольник по центру и размеру.
    init(centerX: Double, centerY: Double, w: Double, h: Double) {
        self.init(x: centerX - w / 2, y: centerY - h / 2, w: w, h: h)
    }

    /// Прямоугольник из прямоугольника конфигурации.
    init(_ rect: FurnitureRect) {
        self.init(x: rect.x, y: rect.y, w: rect.w, h: rect.h)
    }

    /// Левый край в логических координатах.
    var left: Double { x }
    /// Верхний край в логических координатах.
    var top: Double { y }
    /// Правый край в логических координатах.
    var right: Double { x + w }
    /// Нижний край в логических координатах.
    var bottom: Double { y + h }
    /// Центр в логических координатах.
    var center: CGPoint { CGPoint(x: x + w / 2, y: y + h / 2) }
}

/// Перевод логических координат в координаты сцены.
func scenePoint(x: Double, y: Double) -> CGPoint {
    CGPoint(x: x, y: Logical.height - y)
}

/// Перевод логических координат в координаты сцены.
func scenePoint(_ point: CGPoint) -> CGPoint {
    scenePoint(x: Double(point.x), y: Double(point.y))
}

/// Цвет из палитры: `#rrggbb` → `SKColor`.
extension SKColor {
    convenience init(hex: String) {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text.removeFirst() }
        var value: UInt64 = 0
        Scanner(string: text).scanHexInt64(&value)
        let red = CGFloat((value & 0xff0000) >> 16) / 255
        let green = CGFloat((value & 0x00ff00) >> 8) / 255
        let blue = CGFloat(value & 0x0000ff) / 255
        self.init(red: red, green: green, blue: blue, alpha: 1)
    }
}

/// Кнопка: скруглённый прямоугольник с подписью и действием.
final class GameButton: SKNode {
    private let shape: SKShapeNode
    private let label: SKLabelNode
    private var action: (() -> Void)?
    private var enabled = true

    /// Создаёт кнопку.
    init(rect: LogicalRect, title: String, color: SKColor = SKColor(hex: "#3a2c24"), fontSize: CGFloat = 17) {
        // Прямоугольник фигуры строится вокруг нуля: путь SKShapeNode рисуется
        // от начала координат узла, а не от его центра.
        shape = SKShapeNode(
            rect: CGRect(x: -rect.w / 2, y: -rect.h / 2, width: rect.w, height: rect.h),
            cornerRadius: 10
        )
        shape.fillColor = color
        shape.strokeColor = SKColor(hex: "#241a14")
        shape.lineWidth = 2
        shape.position = .zero

        // Шрифт задаётся до текста: иначе ширина подписи считается по
        // предыдущему шрифту и текст вылезает из кнопки.
        label = SKLabelNode()
        label.fontName = "AvenirNext-Bold"
        label.fontSize = fontSize
        label.text = title
        label.fontColor = SKColor(hex: "#f6e7d2")
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        label.position = .zero

        super.init()
        // Кнопка стоит в центре своего прямоугольника: подпись и фигура
        // рисуются от её начала координат.
        position = scenePoint(rect.center)
        addChild(shape)
        addChild(label)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) не поддерживается")
    }

    /// Действие по нажатию.
    var onTap: (() -> Void)? {
        get { action }
        set { action = newValue }
    }

    /// Меняет подпись.
    func setTitle(_ title: String) {
        label.text = title
    }

    /// Включает или выключает кнопку.
    func setEnabled(_ enabled: Bool) {
        self.enabled = enabled
        alpha = enabled ? 1 : 0.5
    }

    /// Нажата ли кнопка в логической точке.
    func contains(logicalX x: Double, logicalY y: Double, rect: LogicalRect) -> Bool {
        enabled && x >= rect.left && x <= rect.right && y >= rect.top && y <= rect.bottom
    }
}

/// Панель: скруглённый прямоугольник без подписи.
@MainActor
func makePanel(rect: LogicalRect, color: SKColor, radius: CGFloat = 12) -> SKShapeNode {
    let shape = SKShapeNode(
        rect: CGRect(x: -rect.w / 2, y: -rect.h / 2, width: rect.w, height: rect.h),
        cornerRadius: radius
    )
    shape.fillColor = color
    shape.strokeColor = SKColor(hex: "#241a14")
    shape.lineWidth = 2
    shape.position = scenePoint(rect.center)
    return shape
}

/// Подпись с системным шрифтом.
@MainActor
func makeLabel(
    _ text: String,
    size: CGFloat,
    color: SKColor = SKColor(hex: "#f6e7d2"),
    align: NSTextAlignment = .left,
    fontName: String = "AvenirNext-Medium"
) -> SKLabelNode {
    // Шрифт и размер задаются до текста: SpriteKit считает ширину подписи по
    // текущему шрифту, и смена шрифта после текста ширину не пересчитывает —
    // жирный текст вылезал за подложку и за края поля.
    let label = SKLabelNode()
    label.fontName = fontName
    label.fontSize = size
    label.text = text
    label.fontColor = color
    label.horizontalAlignmentMode = align == .center ? .center : (align == .right ? .right : .left)
    label.verticalAlignmentMode = .center
    return label
}

/// Подпись на месте: ставит её в логическую точку.
@MainActor
func placeLabel(_ label: SKLabelNode, x: Double, y: Double) {
    label.position = scenePoint(x: x, y: y)
}
