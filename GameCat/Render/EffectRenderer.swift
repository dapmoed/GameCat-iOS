import SpriteKit
import GameCatCore

/**
 Рисует игровые эффекты поверх кадра: укус, промах, яд, урон, крик, лазер,
 смена возраста, смена комнаты, подбор.

 Порт `src/game/render.ts` (функция `drawEffects`) веб-версии. Сроки эффектов
 берутся из `EFFECTS` конфигурации ядра.

 В пакете арта нет спрайтов эффектов, поэтому эффекты рисуются фигурами
 SpriteKit: кольцами, полосой и лучом. Цвета — из палитры ядра.
 */
final class EffectRenderer: SKNode {
    /// Нарисованные эффекты: по ним же считается, что пора убирать.
    private var active: [Effect] = []
    /// Узлы нарисованных эффектов.
    private var nodes: [SKNode] = []

    override init() {
        super.init()
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) не поддерживается")
    }

    // MARK: - Рисование

    /// Рисует эффекты поверх кадра.
    /// - Parameters:
    ///   - effects: список эффектов партии.
    ///   - time: игровое время, с.
    ///   - state: состояние партии: нужны положение кота и кот для луча.
    func draw(effects: [Effect], time: Double, state: GameState) {
        removeAllChildren()
        active = []
        nodes = []

        for effect in effects where effect.until > time {
            guard let node = makeNode(effect, time: time, state: state) else { continue }
            active.append(effect)
            nodes.append(node)
            addChild(node)
        }
    }

    /// Убирает истёкшие эффекты: их узлы снимаются со сцены.
    /// - Parameter now: игровое время, с.
    func prune(now: Double) {
        var keptEffects: [Effect] = []
        var keptNodes: [SKNode] = []
        for (index, effect) in active.enumerated() where index < nodes.count {
            if effect.until > now {
                keptEffects.append(effect)
                keptNodes.append(nodes[index])
            } else {
                nodes[index].removeFromParent()
            }
        }
        active = keptEffects
        nodes = keptNodes
    }

    // MARK: - Узлы эффектов

    /// Узел одного эффекта.
    private func makeNode(_ effect: Effect, time: Double, state: GameState) -> SKNode? {
        let remaining = effectLeft(effect, time)
        switch effect.kind {
        case .bite:
            return makeFlash(at: effect, radius: 14, width: 3, color: PALETTE.effects.bite, alpha: remaining / EFFECTS.bite)
        case .miss:
            return makeFlash(at: effect, radius: 8, width: 2, color: PALETTE.effects.miss, alpha: remaining / EFFECTS.miss)
        case .hurt:
            return makeFlash(
                at: effect,
                radius: 34,
                width: 4,
                color: PALETTE.effects.bite,
                alpha: remaining / EFFECTS.hurt,
                position: scenePoint(x: state.cat.x, y: state.cat.y)
            )
        case .yell:
            return makeYell(state: state, alpha: remaining / EFFECTS.yell)
        case .laser:
            return makeLaser(effect, state: state, alpha: remaining / EFFECTS.laser)
        case .poison:
            return makePoisonVeil()
        case .age, .room:
            return makeNotice(effect, alpha: min(1, remaining))
        case .pickup, .itemBuff:
            return makePickup(effect, remaining: remaining)
        }
    }

    /**
     Вспышка: кольцо вокруг точки.

     Укус — рваное кольцо вокруг схватки, промах — тонкий серый кружок, урон —
     красное кольцо вокруг кота.
     */
    private func makeFlash(
        at effect: Effect,
        radius: CGFloat,
        width: CGFloat,
        color: String,
        alpha: Double,
        position: CGPoint? = nil
    ) -> SKNode {
        let node = SKShapeNode(circleOfRadius: radius)
        node.strokeColor = frameColor(color)
        node.lineWidth = width
        node.fillColor = .clear
        node.position = position ?? scenePoint(x: effect.x, y: effect.y)
        node.alpha = CGFloat(min(1, alpha))
        return node
    }

    /// Крик: два концентрических кольца вокруг кота.
    private func makeYell(state: GameState, alpha: Double) -> SKNode {
        let group = SKNode()
        for radius in [CGFloat(60), CGFloat(39)] {
            let ring = SKShapeNode(circleOfRadius: radius)
            ring.strokeColor = frameColor(PALETTE.effects.buff)
            ring.lineWidth = 2
            ring.fillColor = .clear
            ring.position = scenePoint(x: state.cat.x, y: state.cat.y)
            group.addChild(ring)
        }
        group.alpha = CGFloat(min(1, alpha))
        return group
    }

    /**
     Лазер: луч от глаз кота к цели и вспышка в цели.

     Луч идёт ступенчатыми квадратами по пиксельной сетке, как в веб-версии.
     */
    private func makeLaser(_ effect: Effect, state: GameState, alpha: Double) -> SKNode {
        let group = SKNode()
        let from = scenePoint(x: state.cat.x, y: state.cat.y)
        let to = scenePoint(x: effect.x, y: effect.y)

        let beam = SKShapeNode(path: beamPath(from: from, to: to))
        beam.fillColor = frameColor(PALETTE.enemies.gold)
        beam.strokeColor = .clear
        group.addChild(beam)

        let burst = SKShapeNode(circleOfRadius: 12)
        burst.fillColor = frameColor(PALETTE.effects.buff)
        burst.strokeColor = .clear
        burst.position = to
        group.addChild(burst)

        let core = SKShapeNode(circleOfRadius: 12 / 2.6)
        core.fillColor = .white
        core.strokeColor = .clear
        core.position = to
        group.addChild(core)

        group.alpha = CGFloat(min(1, alpha))
        return group
    }

    /// Луч лазера: ступенчатая линия по пиксельной сетке.
    private func beamPath(from: CGPoint, to: CGPoint) -> CGPath {
        let width: CGFloat = 2
        let dx = to.x - from.x
        let dy = to.y - from.y
        let distance = (dx * dx + dy * dy).squareRoot()
        let steps = max(1, Int(ceil(distance / width)))
        let path = CGMutablePath()
        for step in 0...steps {
            let t = CGFloat(step) / CGFloat(steps)
            let x = (from.x + dx * t).rounded()
            let y = (from.y + dy * t).rounded()
            path.addRect(CGRect(x: x, y: y, width: width, height: width))
        }
        return path
    }

    /// Яд: зелёная пелена на всё поле.
    private func makePoisonVeil() -> SKNode {
        let veil = SKShapeNode(
            rect: CGRect(x: 0, y: 0, width: Logical.width, height: Logical.height)
        )
        veil.fillColor = frameColor(PALETTE.effects.poison, alpha: 40.0 / 255.0)
        veil.strokeColor = .clear
        veil.position = scenePoint(x: SCREEN.width / 2, y: SCREEN.height / 2)
        return veil
    }

    /**
     Смена возраста или комнаты: надпись по центру поля.

     В веб-версии надпись обрезается краями экрана, здесь она должна помещаться
     целиком: шрифт уменьшается, пока текст не влезет в поле.
     */
    private func makeNotice(_ effect: Effect, alpha: Double) -> SKNode {
        let text = effect.text ?? ""
        let fontName = "AvenirNext-Bold"
        var fontSize: CGFloat = 30
        let maxWidth = SCREEN.width - 24
        var textWidth = EffectRenderer.textWidth(text, fontName: fontName, size: fontSize)
        if textWidth > maxWidth {
            fontSize = fontSize * CGFloat(maxWidth / textWidth)
            textWidth = EffectRenderer.textWidth(text, fontName: fontName, size: fontSize)
        }

        let label = makeLabel(
            text,
            size: fontSize,
            color: frameColor(PALETTE.hud.text),
            align: .center,
            fontName: fontName
        )
        label.position = scenePoint(x: SCREEN.width / 2, y: 220)
        label.alpha = CGFloat(min(1, alpha))
        return label
    }

    /// Ширина текста подписи в логических точках.
    private static func textWidth(_ text: String, fontName: String, size: CGFloat) -> Double {
        let font = UIFont(name: fontName, size: size) ?? UIFont.systemFont(ofSize: size, weight: .bold)
        return (text as NSString).size(withAttributes: [.font: font]).width
    }

    /**
     Подбор: подпись с текстом подбора на подложке.

     Подпись остаётся внутри поля, даже если вещь стоит у боковой стены.
     */
    private func makePickup(_ effect: Effect, remaining: Double) -> SKNode {
        let group = SKNode()
        let text = effect.text ?? ""
        // Шрифт подписи один и тот же для измерения и для рисования: Avenir Next
        // шире системного, и длинная подпись вылезала за подложку и за поле.
        let fontName = "AvenirNext-Bold"
        var fontSize: CGFloat = 22
        var textWidth = EffectRenderer.textWidth(text, fontName: fontName, size: fontSize)
        let maxWidth = SCREEN.width - 12
        if textWidth > maxWidth {
            fontSize = fontSize * CGFloat(maxWidth / textWidth)
            textWidth = EffectRenderer.textWidth(text, fontName: fontName, size: fontSize)
        }

        let label = makeLabel(
            text,
            size: fontSize,
            color: effect.kind == .itemBuff
                ? frameColor(PALETTE.effects.buff)
                : frameColor(PALETTE.hud.panel),
            align: .center,
            fontName: fontName
        )

        let halfWidth = ceil(textWidth / 2) + 10
        let x = max(Double(halfWidth) + 6, min(SCREEN.width - Double(halfWidth) - 6, effect.x))
        let y = effect.y - 36 > HUD.hint.y + HUD.hint.h + 16 ? effect.y - 36 : effect.y + 36

        let panel = SKShapeNode(rect: CGRect(x: -halfWidth, y: -16, width: halfWidth * 2, height: 32))
        panel.fillColor = frameColor(PALETTE.hud.text)
        panel.strokeColor = .clear
        panel.position = scenePoint(x: x, y: y)
        group.addChild(panel)

        label.position = scenePoint(x: x, y: y)
        group.addChild(label)

        // Блеск на подборе баффа: короткий блик в точке вещи.
        if effect.kind == .itemBuff, remaining > EFFECTS.itemBuff - 0.25 {
            if let glint = AssetLibrary.shared.texture(ExtraAsset.glint.rawValue) {
                let sprite = SKSpriteNode(texture: glint)
                sprite.size = AssetLibrary.shared.size(ExtraAsset.glint.rawValue)
                sprite.anchorPoint = CGPoint(x: 0.5, y: 0.5)
                sprite.position = scenePoint(x: effect.x, y: effect.y)
                group.addChild(sprite)
            }
        }

        group.alpha = CGFloat(min(1, remaining / 0.3))
        return group
    }
}
