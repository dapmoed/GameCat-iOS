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
