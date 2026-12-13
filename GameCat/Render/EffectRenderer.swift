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
    private(set) var created = 0
    private var nodes: [Effect: SKNode] = [:]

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
        guard !effects.isEmpty || !nodes.isEmpty else { return }
        var keep: [Effect: SKNode] = [:]
        for effect in effects where effect.until > time {
            guard keep[effect] == nil else { continue }
            let remaining = effect.until - time
            let duration = effectDuration(effect.kind)
            if effect.kind == .age || effect.kind == .room { continue }
            let glint = effect.kind == .pickup || effect.kind == .itemBuff
            if glint && remaining <= duration - 0.22 { continue }
            let node: SKNode
            if let existing = nodes.removeValue(forKey: effect) {
                node = existing
            } else {
                guard let fresh = makeNode(effect, time: time, state: state) else { continue }
                node = fresh
                created += 1
                addChild(node)
            }
            if effect.kind == .hurt { node.position = scenePoint(x: state.cat.x, y: state.cat.y) }
            if !glint && effect.kind != .poison { node.alpha = min(1, remaining / duration) }
            keep[effect] = node
        }
        for old in nodes.values { old.removeFromParent() }
        nodes = keep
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
            return makeYell(effect, state: state, alpha: remaining / EFFECTS.yell)
        case .laser:
            return makeLaser(effect, state: state, alpha: remaining / EFFECTS.laser)
        case .poison:
            return makePoisonVeil()
        case .age, .room:
            return nil
        case .pickup, .itemBuff:
            guard remaining > effectDuration(effect.kind) - 0.22,
                  let texture = AssetLibrary.shared.texture(ExtraAsset.glint.rawValue) else { return nil }
            let glint = SKSpriteNode(texture: texture)
            glint.size = AssetLibrary.shared.size(ExtraAsset.glint.rawValue)
            glint.position = scenePoint(x: effect.x, y: effect.y)
            return glint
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
    private func makeYell(_ effect: Effect, state: GameState, alpha: Double) -> SKNode {
        let group = SKNode()
        for radius in [CGFloat(effectiveYellRadius(state)), CGFloat(39)] {
            let ring = SKShapeNode(circleOfRadius: radius)
            ring.strokeColor = frameColor(PALETTE.effects.buff)
            ring.lineWidth = 2
            ring.fillColor = .clear
            ring.position = scenePoint(x: effect.x, y: effect.y)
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
        veil.position = .zero
        return veil
    }

}
