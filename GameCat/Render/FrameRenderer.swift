import ImageIO
import SpriteKit
import GameCatCore

/**
 Отрисовка игрового кадра: комната, прицелы, враги, летящий клубок, мебель,
 находки, кот, кусающие враги.

 Порт `src/game/render.ts` веб-версии. Порядок слоёв снизу вверх тот же:

     комната → прицелы → враги → клубок → мебель → находки → кот → кусающие враги

 Эффекты поверх всего рисует `EffectRenderer`.

 Все координаты — логические (начало сверху слева, `y` вниз); перевод в
 координаты сцены делает `scenePoint`. Картинки пакета арта нарисованы на сетке
 270 × 480 и выводятся вдвое больше, поэтому в сцене ничего не сглаживается.
 */
final class FrameRenderer: SKNode {
    // MARK: - Слои кадра

    /// Слой фона комнаты.
    let roomLayer = SKNode()
    /// Слой прицелов: подсказка первой волны и метка броска.
    let targetLayer = SKNode()
    /// Слой врагов.
    let enemyLayer = SKNode()
    /// Слой летящего клубка.
    let projectileLayer = SKNode()
    /// Слой мебели поверх врагов.
    let furnitureLayer = SKNode()
    /// Слой находок.
    let itemLayer = SKNode()
    /// Слой кота.
    let catLayer = SKNode()
    /// Слой врагов, которые сейчас кусают кота: они поверх кота.
    let attackerLayer = SKNode()

    /// Находка-подсказка: её рисуют контуром.
    var highlightedItemId: Int?

    private var library: AssetLibrary { AssetLibrary.shared }

    private var roomSprite: SKSpriteNode?
    private var catSprite: SKSpriteNode?
    private var furnitureCache: [RoomId: [FurniturePiece]] = [:]

    private let enemyPool: FrameSpritePool
    private let attackerPool: FrameSpritePool
    private let itemPool: FrameSpritePool
    private let projectilePool: FrameSpritePool

    override init() {
        enemyPool = FrameSpritePool()
        attackerPool = FrameSpritePool()
        itemPool = FrameSpritePool()
        projectilePool = FrameSpritePool()
        super.init()

        // Порядок слоёв задаём явно: у сцены включён `ignoresSiblingOrder`, и
        // слои с одинаковым `zPosition` SpriteKit переставляет как попало —
        // кот и находки уезжали под фон комнаты.
        roomLayer.zPosition = 0
        targetLayer.zPosition = 1
        enemyLayer.zPosition = 2
        projectileLayer.zPosition = 3
        furnitureLayer.zPosition = 4
        itemLayer.zPosition = 5
        catLayer.zPosition = 6
        attackerLayer.zPosition = 7

        addChild(roomLayer)
        addChild(targetLayer)
        addChild(enemyLayer)
        addChild(projectileLayer)
        addChild(furnitureLayer)
        addChild(itemLayer)
        addChild(catLayer)
        addChild(attackerLayer)
        enemyPool.attach(to: enemyLayer)
        attackerPool.attach(to: attackerLayer)
        itemPool.attach(to: itemLayer)
        projectilePool.attach(to: projectileLayer)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) не поддерживается")
    }

    // MARK: - Кадр

    /// Рисует кадр по состоянию партии.
    /// - Parameters:
    ///   - state: состояние партии.
    ///   - effects: активные эффекты: по ним выбирается поза кота.
    ///   - time: игровое время, с.
    func draw(state: GameState, effects: [Effect], time: Double) {
        let art = state.phase == .menu ? RoomArtwork.load(state.wave.room) : state.artwork
        if let art {
            drawArtwork(art, state)
        } else {
            if activeArt != nil {
                activeArt = nil
                objects.removeAll()
                roomLayer.removeAllChildren()
                itemLayer.removeAllChildren()
            }
            drawRoom(state.wave.room)
            drawFurniture(state.wave.room)
            drawItems(state)
        }
        drawTargets(state, time: time)
        drawEnemies(state, time: time)
        drawProjectiles(state)
        drawCat(state, effects: effects, time: time)
        drawAttackers(state, time: time)
    }

    // Слои хранятся в координатах исходной иллюстрации. Узлы живут всю комнату.
    private var activeArt: URL?
    private var markerPool: [SKNode] = []
    private struct BadgeState: Equatable {
        let id, hp, index: Int
        let kind: EnemyKind
        let active, stunned, reversed: Bool
    }
    private var decorations: [ObjectIdentifier: BadgeState] = [:]
    private var objects: [String: (body: SKNode, outline: SKNode)] = [:]

    private func drawArtwork(_ art: RoomArtwork, _ state: GameState) {
        if activeArt != art.directory {
            activeArt = art.directory
            roomLayer.removeAllChildren()
            furnitureLayer.removeAllChildren()
            itemLayer.removeAllChildren()
            roomSprite = nil
            objects.removeAll()
            func add(_ name: String, _ parent: SKNode, _ x: Int = 0, _ y: Int = 0, _ z: CGFloat = 0) -> SKNode {
                let url = art.directory.appendingPathComponent(name + ".png")
                guard let image = UIImage(contentsOfFile: url.path)?.cgImage else {
                    assertionFailure("Нет слоя " + name)
                    return SKNode()
                }
                let texture = SKTexture(cgImage: image)
                texture.filteringMode = .nearest
                let node = SKSpriteNode(texture: texture)
                node.name = name
                node.anchorPoint = CGPoint(x: 0, y: 1)
                node.position = scenePoint(x: Double(x), y: Double(192+y))
                node.size = CGSize(width: image.width, height: image.height)
                node.zPosition = z
                parent.addChild(node)
                return node
            }
            _ = add("floor", roomLayer)
            for (index, part) in (art.parts + art.decor).enumerated() {
                _ = add(part.key, furnitureLayer, part.x, part.y, CGFloat(index) / 1000)
            }
            for item in art.items {
                let group = SKNode()
                itemLayer.addChild(group)
                _ = add("shadow-" + item.key, group, item.left, item.top)
                _ = add("item-" + item.key, group, item.left, item.top, 0.1)
                let hint = add("hint-" + item.key, group, item.left, item.top, 0.2)
                objects[item.key] = (group, hint)
            }
        }
        for (kind, nodes) in objects {
            let item = state.items.first { $0.objectKey == kind }
            nodes.body.isHidden = state.searchKeys?.contains(kind) == true && item == nil && state.phase != .lost
            nodes.outline.isHidden = state.hintItemId == nil || state.hintItemId != item?.id
        }
    }

    // MARK: - Комната

    /// Рисует фон комнаты: та же картинка, что и в веб-версии.
    private func drawRoom(_ room: RoomId) {
        guard let path = library.roomPath(room: room) else { return }
        let node: SKSpriteNode
        if let existing = roomSprite {
            node = existing
        } else {
            node = SKSpriteNode()
            roomSprite = node
            roomLayer.addChild(node)
        }
        node.texture = library.texture(path)
        node.size = library.size(path)
        node.anchorPoint = anchorPoint(for: path, size: node.size)
        // Опорная точка комнаты — её левый верхний угол.
        node.position = scenePoint(x: 0, y: 0)
    }

    /**
     Рисует мебель поверх врагов.

     Это та же картинка комнаты, вырезанная по прямоугольникам мебели из
     конфигурации. Поэтому враг, который выходит из-под шкафа, остаётся за ней.

     Прямоугольники мебели заданы в логических координатах поля 540 × 960, а
     картинка комнаты нарисована на сетке 270 × 480, поэтому каждый прямоугольник
     делится пополам, и кусок вырезается в пикселях картинки.
     */
    private func drawFurniture(_ room: RoomId) {
        furnitureLayer.removeAllChildren()
        for piece in furniturePieces(for: room) {
            let node = SKSpriteNode(texture: piece.texture)
            node.size = piece.size
            node.anchorPoint = CGPoint(x: 0, y: 1)
            node.position = scenePoint(piece.origin)
            furnitureLayer.addChild(node)
        }
    }

    /// Кусок мебели: вырезанный из картинки комнаты прямоугольник.
    private struct FurniturePiece {
        /// Текстура куска.
        let texture: SKTexture
        /// Размер куска в логических точках.
        let size: CGSize
        /// Левый верхний угол куска в логических координатах.
        let origin: CGPoint
    }

    /// Куски мебели комнаты; вырезаются один раз и запоминаются.
    private func furniturePieces(for room: RoomId) -> [FurniturePiece] {
        if let cached = furnitureCache[room] { return cached }
        guard let path = library.roomPath(room: room), let image = loadImage(path) else {
            furnitureCache[room] = []
            return []
        }

        // Сетка картинки комнаты: 270 × 480, поле — 540 × 960.
        let gridWidth: CGFloat = 270
        let factor = CGFloat(image.width) / gridWidth
        let art = CGRect(origin: .zero, size: CGSize(width: image.width, height: image.height))
        var pieces: [FurniturePiece] = []

        for rect in FURNITURE.rects(room) {
            // Прямоугольник мебели в пикселях картинки: логические координаты
            // делятся пополам.
            let piece = CGRect(
                x: CGFloat(rect.x) / 2 * factor,
                y: CGFloat(rect.y) / 2 * factor,
                width: CGFloat(rect.w) / 2 * factor,
                height: CGFloat(rect.h) / 2 * factor
            ).intersection(art)
            guard !piece.isNull, piece.width > 0, piece.height > 0 else { continue }
            guard let cropped = image.cropping(to: piece) else { continue }

            let texture = SKTexture(cgImage: cropped)
            texture.filteringMode = .nearest
            pieces.append(
                FurniturePiece(
                    texture: texture,
                    size: CGSize(width: piece.width / factor * 2, height: piece.height / factor * 2),
                    origin: CGPoint(x: piece.minX / factor * 2, y: piece.minY / factor * 2)
                )
            )
        }

        furnitureCache[room] = pieces
        return pieces
    }

    /// Картинка пакета арта как изображение CoreGraphics: нужно, чтобы вырезать мебель.
    private func loadImage(_ path: String) -> CGImage? {
        guard let url = Bundle.main.url(
            forResource: path,
            withExtension: nil,
            subdirectory: AssetLibrary.artDirectory
        ) else { return nil }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    // MARK: - Прицелы

    /// Метки ставим только на подходящие для клубка цели.
    private func drawTargets(_ state: GameState, time: Double) {
        var count = 0
        for enemy in state.enemies where canThrow(state, at: enemy) {
            if count == markerPool.count {
                let mark = makeBallMark()
                targetLayer.addChild(mark)
                markerPool.append(mark)
            }
            markerPool[count].isHidden = false
            markerPool[count].position = scenePoint(x: enemy.x, y: enemy.y)
            count += 1
        }
        for mark in markerPool.dropFirst(count) { mark.isHidden = true }
    }

    private func makeBallMark() -> SKNode {
        let box: CGFloat = 32
        let length: CGFloat = 4
        let path = CGMutablePath()
        let corners = [
            CGPoint(x: -box / 2, y: -box / 2),
            CGPoint(x: box / 2, y: -box / 2),
            CGPoint(x: -box / 2, y: box / 2),
            CGPoint(x: box / 2, y: box / 2),
        ]
        let directions = [
            CGPoint(x: 1, y: 1),
            CGPoint(x: -1, y: 1),
            CGPoint(x: 1, y: -1),
            CGPoint(x: -1, y: -1),
        ]
        for (corner, direction) in zip(corners, directions) {
            path.move(to: corner)
            path.addLine(to: CGPoint(x: corner.x + direction.x * length, y: corner.y + direction.y * length))
        }
        return makeMark(path: path, color: frameColor(PALETTE.effects.buff))
    }

    /// Метка из линий: тёмный контур снизу, сама фигура сверху.
    private func makeMark(path: CGPath, color: SKColor) -> SKNode {
        let group = SKNode()
        let outline = SKShapeNode(path: path)
        outline.strokeColor = SKColor(hex: "#241a14")
        outline.lineWidth = 4
        outline.fillColor = .clear
        let shape = SKShapeNode(path: path)
        shape.strokeColor = color
        shape.lineWidth = 2
        shape.fillColor = .clear
        group.addChild(outline)
        group.addChild(shape)
        return group
    }

    // MARK: - Враги

    /// Рисует врагов, кроме тех, кто сейчас кусает кота.
    private func drawEnemies(_ state: GameState, time: Double) {
        enemyPool.begin()
        for enemy in state.enemies where !inContact(state, enemy) {
            let node = enemyPool.next()
            fill(node, with: enemy, state: state, time: time)
        }
        enemyPool.finish()
    }

    /// Рисует врагов, дошедших до кота: они поверх кота, иначе напавший враг
    /// прячется за картинкой кота и его не видно.
    private func drawAttackers(_ state: GameState, time: Double) {
        attackerPool.begin()
        for enemy in state.enemies where inContact(state, enemy) {
            let node = attackerPool.next()
            fill(node, with: enemy, state: state, time: time)
        }
        attackerPool.finish()
    }

    /// Спрайт врага: по виду и состоянию, с оглушением и звёздочками.
    private func fill(_ node: SKSpriteNode, with enemy: EnemyState, state: GameState, time: Double) {
        let stunned = time < enemy.stunUntil
        let spriteState: EnemySpriteState = stunned ? .stunned : .active
        guard let path = library.enemyPath(kind: enemy.kind, state: spriteState) else {
            node.isHidden = true
            return
        }
        node.isHidden = false
        node.texture = library.texture(path)
        node.size = library.size(path)
        node.anchorPoint = anchorPoint(for: path, size: node.size)
        node.position = scenePoint(x: enemy.x, y: enemy.y)
        // Все враги нарисованы в одном ракурсе: «влево» получается зеркалом.
        node.xScale = enemyLooksLeft(enemy) ? -1 : 1
        node.alpha = 1

        // Оглушение: звёздочки над головой врага.
        // Последняя цель в массиве видна поверх предыдущих, как в targetAt.
        node.zPosition = CGFloat(state.enemies.firstIndex { $0.id == enemy.id } ?? 0) * 0.01
        let queued = state.cat.targetQueue.firstIndex(of: enemy.id)
        let active = state.cat.currentTarget == enemy.id && state.cat.lungePhase != .return
        let key = ObjectIdentifier(node)
        let badgeState = BadgeState(id: enemy.id, hp: enemy.hp, index: queued ?? -1, kind: enemy.kind,
                                    active: active, stunned: stunned, reversed: node.xScale < 0)
        if decorations[key] == badgeState { return }
        decorations[key] = badgeState
        node.removeAllChildren()
        let dangerous = ENEMIES.def(enemy.kind).poison != nil
        if active || queued != nil || dangerous {
            let badge = SKNode()
            badge.xScale = node.xScale
            badge.position = CGPoint(x: 0, y: -ENEMIES.def(enemy.kind).radius - 10)
            let disk = SKShapeNode(circleOfRadius: 13)
            disk.fillColor = SKColor(hex: dangerous ? "#8f2632" : "#332419")
            disk.strokeColor = .white
            badge.addChild(disk)
            let mark = active ? "◎" : queued.map { String($0 + 1) } ?? "!"
            let label = makeLabel(mark, size: 18, color: .white, align: .center, fontName: "AvenirNext-Bold")
            label.zPosition = 0.001
            badge.addChild(label)
            node.addChild(badge)
        }
        if enemy.kind == WAVES.boss.kind {
            let bar = SKNode()
            bar.xScale = node.xScale
            bar.position = CGPoint(x: 0, y: ENEMIES.def(enemy.kind).radius + 14)
            for i in 0..<bossHits() {
                let pip = SKSpriteNode(color: SKColor(hex: i < enemy.hp ? "#ffc55a" : "#4c382d"),
                                       size: CGSize(width: 11, height: 7))
                pip.position.x = CGFloat(i-2) * 13
                bar.addChild(pip)
            }
            node.addChild(bar)
        }
        if stunned, let stars = library.texture(ExtraAsset.stunStars.rawValue) {
            let star = SKSpriteNode(texture: stars)
            star.size = library.size(ExtraAsset.stunStars.rawValue)
            star.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            star.position = CGPoint(x: 0, y: ENEMIES.def(enemy.kind).radius + (enemy.kind == .rat ? 32 : 10))
            node.addChild(star)
        }
    }

    /// Смотрит ли враг влево: четыре нарисованных направления, без поворота.
    private func enemyLooksLeft(_ enemy: EnemyState) -> Bool {
        if abs(enemy.dirX) >= abs(enemy.dirY) {
            return enemy.dirX < 0
        }
        return false
    }

    // MARK: - Летящий клубок

    /// Рисует летящий клубок.
    private func drawProjectiles(_ state: GameState) {
        projectilePool.begin()
        for projectile in state.projectiles {
            let node = projectilePool.next()
            let path = ExtraAsset.yarn.rawValue
            guard let texture = library.texture(path) else {
                node.isHidden = true
                continue
            }
            node.isHidden = false
            node.texture = texture
            node.size = library.size(path)
            node.anchorPoint = anchorPoint(for: path, size: node.size)
            node.position = scenePoint(x: projectile.x, y: projectile.y)
            node.alpha = 1
        }
        projectilePool.finish()
    }

    // MARK: - Находки

    /// Рисует находки: своей картинкой, а подсказанная — ещё и контуром.
    private func drawItems(_ state: GameState) {
        itemPool.begin()
        for (index, item) in state.items.enumerated() {
            let highlighted = item.id == highlightedItemId || item.id == state.hintItemId
            var path = library.findPath(kind: item.kind)

            if path == nil {
                // Запасной силуэт мебели, пока у находки нет своей картинки.
                let fallback = fallbackSprites(room: item.room)
                let sprite = fallback[index % max(fallback.count, 1)]
                path = library.furnitureItemPath(sprite: sprite)
                if highlighted, let outline = library.furnitureItemPath(sprite: sprite, outline: true) {
                    addItemSprite(outline, at: item)
                }
            } else if highlighted, let outline = library.findOutlinePath(kind: item.kind) {
                addItemSprite(outline, at: item)
            }

            guard let path else { continue }
            addItemSprite(path, at: item)
        }
        itemPool.finish()
    }

    /// Добавляет спрайт находки в слой вещей.
    private func addItemSprite(_ path: String, at item: ItemState) {
        let node = itemPool.next()
        node.isHidden = false
        node.texture = library.texture(path)
        node.size = library.size(path)
        node.anchorPoint = anchorPoint(for: path, size: node.size)
        node.position = scenePoint(x: item.x, y: item.y)
        node.alpha = 1
        node.xScale = 1
    }

    /// Запасные силуэты находок по комнатам.
    private func fallbackSprites(room: RoomId) -> [ItemSprite] {
        switch room {
        case .kitchen: return [.cup, .plate]
        case .pantry: return [.jar, .sack]
        case .attic, .library, .workshop, .greenhouse: return [.box, .spool]
        }
    }

    // MARK: - Кот

    /// Рисует кота: спрайт по возрасту и позе, зеркальный, если смотрит влево.
    private func drawCat(_ state: GameState, effects: [Effect], time: Double) {
        let pose = catPose(state, effects, time)
        guard let path = library.catPath(age: state.cat.age, pose: pose) else { return }
        let node: SKSpriteNode
        if let existing = catSprite {
            node = existing
        } else {
            node = SKSpriteNode()
            catSprite = node
            catLayer.addChild(node)
        }
        node.texture = library.texture(path)
        node.size = library.size(path)
        node.anchorPoint = anchorPoint(for: path, size: node.size)
        node.position = scenePoint(x: state.cat.x, y: state.cat.y)
        node.xScale = catLooksLeft(state) ? -1 : 1
        node.alpha = 1
    }

    /// Поза кота по состоянию партии и эффектам.
    private func catPose(_ state: GameState, _ effects: [Effect], _ now: Double) -> CatPose {
        if state.phase == .lost { return .sad }
        if hasEffect(effects, now, .hurt) { return .hurt }
        if hasEffect(effects, now, .yell) { return .yell }
        if hasEffect(effects, now, .laser) { return .laser }
        if state.cat.lungePhase == .bite { return .bite }
        if state.cat.lungePhase == .toTarget { return .pounce }
        return .sit
    }

    /// Смотрит ли кот влево: на цель броска или на цель прыжка.
    private func catLooksLeft(_ state: GameState) -> Bool {
        guard let target = state.cat.currentTarget,
              let enemy = state.enemies.first(where: { $0.id == target }) else { return false }
        return enemy.x < state.cat.x
    }

    // MARK: - Общее

    /**
     Опорная точка в координатах SpriteKit.

     В манифесте опорная точка задана в пикселях сетки сверху вниз, а в сцене
     `y` растёт вверх, поэтому вертикаль отражается.
     */
    private func anchorPoint(for path: String?, size: CGSize) -> CGPoint {
        guard size.width > 0, size.height > 0 else { return CGPoint(x: 0.5, y: 0.5) }
        let pivot = library.pivot(path)
        return CGPoint(x: pivot.x / size.width, y: 1 - pivot.y / size.height)
    }
}

/**
 Пул спрайтов: узлы переиспользуются между кадрами, лишние — прячутся.

 Слои кадра перерисовываются каждый кадр, но узлы создаются один раз: иначе
 сцена на 60 кадрах в секунду создавала бы и убирала сотни узлов.
 */
final class FrameSpritePool {
    private weak var layer: SKNode?
    private var nodes: [SKSpriteNode] = []
    private var used = 0

    /// Привязывает пул к слою: спрайты кадра живут в нём.
    func attach(to layer: SKNode) {
        self.layer = layer
    }

    /// Начинает новый кадр.
    @MainActor
    func begin() {
        used = 0
    }

    /// Следующий спрайт кадра: новый или переиспользованный.
    @MainActor
    func next() -> SKSpriteNode {
        if used < nodes.count {
            let node = nodes[used]
            used += 1
            if node.parent == nil { layer?.addChild(node) }
            node.isHidden = false
            return node
        }
        let node = SKSpriteNode()
        nodes.append(node)
        used += 1
        layer?.addChild(node)
        return node
    }

    /// Прячет лишние спрайты: их больше нет в кадре.
    @MainActor
    func finish() {
        for index in used..<nodes.count {
            nodes[index].isHidden = true
        }
    }
}

/**
 Цвет из палитры с прозрачностью.

 Палитра ядра хранит цвета строками `#rrggbb`, поэтому прозрачность добавляется
 здесь: `SKColor(hex:)` всегда непрозрачный.
 */
func frameColor(_ hex: String, alpha: CGFloat = 1) -> SKColor {
    let base = SKColor(hex: hex)
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var baseAlpha: CGFloat = 0
    base.getRed(&red, green: &green, blue: &blue, alpha: &baseAlpha)
    return SKColor(red: red, green: green, blue: blue, alpha: alpha)
}
