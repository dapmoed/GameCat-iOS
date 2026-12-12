/**
 Точки появления врагов: из-под мебели. Раздел дизайна 6.5.

 Враг появляется на кромке мебели и выползает на пол: сперва видна только та
 часть, что уже вышла из-за края. Так враг выходит снизу, из тени мебели, а
 не появляется сверху, на полке.

 Место выбирается так же, как раньше выбиралась точка края экрана: случайно
 и далеко от кота, чтобы волна не стала тяжелее.
 */

/// Насколько глубоко враг заходит за кромку, px: за мебелью его не видно.
private let HIDE_DEPTH: Double = 6

/**
 Запас от кромки, когда враг ползёт вдоль мебели, px.

 Рельс должен быть дальше силуэта врага: иначе враг всё время
 пересекает кромку, и слой мебели закрывает ему часть тела.
 */
private let RAIL_CLEARANCE: Double = 12

/// Минимальное расстояние от кота до места появления, px.
private let MIN_DISTANCE: Double = 300

/// Место появления врага.
public struct SpawnPlace: Sendable {
    /// Точка появления.
    public var x: Double
    public var y: Double
    /// Кромка мебели, из-под которой враг выходит.
    public var edge: FurnitureEdge
    /// Точка вдоль мебели, до которой враг доползёт, прежде чем идти к коту.
    public var rail: Vec

    public init(x: Double, y: Double, edge: FurnitureEdge, rail: Vec) {
        self.x = x
        self.y = y
        self.edge = edge
        self.rail = rail
    }
}

/// Кусок кромки мебели, на котором враг может появиться.
private struct EdgeSegment {
    let edge: FurnitureEdge
    let from: Double
    let to: Double
}

/// Место появления врага.
///
/// - Parameters:
///   - rng: генератор партии.
///   - room: комната волны.
///   - kind: вид врага: от него зависит, насколько далеко от кромки враг
///     ползёт вдоль мебели.
public func randomSpawnPlace(_ rng: any RandomSource, _ room: RoomId, _ kind: EnemyKind, artwork: RoomArtwork? = nil) -> SpawnPlace? {
    if let art = artwork {
        // Боковой вход и поворот отсчитываются от ковра конкретной комнаты.
        let side = rng.int(0, 1) == 0 ? -1 : 1
        let x = SCREEN.catX + Double(side) * 247
        let direction: Double = art.restY > 775 ? -1 : 1
        let y = art.restY + direction * rng.range(135, 195)
        let edge = FurnitureEdge(axis: .y, line: x, side: side, from: y - 10, to: y + 10)
        let turn = Vec(x: SCREEN.catX + Double(side) * 167, y: art.restY + 28 * direction)
        return SpawnPlace(x: x + Double(side) * HIDE_DEPTH, y: y, edge: edge, rail: turn)
    }
    let exits = FURNITURE.exits(room)
    if exits.isEmpty { return nil }

    // Кусок кромки годится, только если враг появится далеко от кота.
    var spots: [EdgeSegment] = []
    var total: Double = 0
    for edge in exits {
        for segment in farSegments(edge) {
            spots.append(EdgeSegment(edge: edge, from: segment.from, to: segment.to))
            total += segment.to - segment.from
        }
    }
    if spots.isEmpty || total <= 0 { return nil }

    // Точка выбирается по длине кромки: враги появляются по всему периметру, а
    // не горсткой у одной полки. Так их путь к коту не совпадает по времени.
    var pick = rng.range(0, total)
    var spot = spots[spots.count - 1]
    for candidate in spots {
        let length = candidate.to - candidate.from
        if pick < length {
            spot = candidate
            break
        }
        pick -= length
    }
    let t = spot.from + pick
    let point = pointOnEdge(spot.edge, t)
    // Враг стартует чуть за кромкой: из-за мебели его ещё не видно.
    let out = outwardDirection(spot.edge)
    return SpawnPlace(
        x: point.x - out.x * HIDE_DEPTH,
        y: point.y - out.y * HIDE_DEPTH,
        edge: spot.edge,
        rail: railPoint(spot.edge, t, rng, kind)
    )
}

/// Отрезок кромки.
private struct EdgeSpan {
    let from: Double
    let to: Double
}

/// Точка вдоль мебели, до которой ползёт враг.
///
/// Вылезший из-под шкафа враг бежит вдоль мебели в сторону, куда его потянуло,
/// и уже оттуда идёт к коту. Так путь врага остаётся длинным, как был, когда
/// враги появлялись у края экрана, и враги не сбегаются у кота толпой.
///
/// Рельс лежит дальше силуэта врага: иначе враг всё время пересекает линию
/// кромки, и слой мебели закрывает ему часть тела.
///
/// Место выхода и генератор здесь не нужны — рельс всегда считается от края
/// кромки, как и в оригинале.
///
/// - Parameters:
///   - edge: кромка мебели.
///   - t: место выхода на кромке.
///   - rng: генератор партии.
///   - kind: вид врага.
private func railPoint(
    _ edge: FurnitureEdge,
    _ t: Double,
    _ rng: any RandomSource,
    _ kind: EnemyKind
) -> Vec {
    let out = outwardDirection(edge)
    let offset = ENEMIES.def(kind).spriteHalf + RAIL_CLEARANCE
    if edge.axis == .x {
        let x = min(max(SCREEN.catX, edge.from), edge.to)
        return Vec(x: x, y: edge.line + out.y * offset)
    }
    let y = min(max(SCREEN.catY, edge.from), edge.to)
    return Vec(x: edge.line + out.x * offset, y: y)
}

/// Куски кромки, на которых враг может появиться: не ближе к коту, чем на
/// `MIN_DISTANCE`.
///
/// - Parameter edge: кромка мебели.
private func farSegments(_ edge: FurnitureEdge) -> [EdgeSpan] {
    let along = edge.axis == .x ? SCREEN.catX : SCREEN.catY
    let across = edge.axis == .x ? SCREEN.catY : SCREEN.catX
    let acrossDistance = abs(edge.line - across)
    if acrossDistance >= MIN_DISTANCE { return [EdgeSpan(from: edge.from, to: edge.to)] }

    // Кот стоит рядом с кромкой: оставляем только те её куски, что дальше
    // него на MIN_DISTANCE.
    let gap = (MIN_DISTANCE * MIN_DISTANCE - acrossDistance * acrossDistance).squareRoot()
    var segments: [EdgeSpan] = []
    if edge.from <= along - gap {
        segments.append(EdgeSpan(from: edge.from, to: min(edge.to, along - gap)))
    }
    if edge.to >= along + gap {
        segments.append(EdgeSpan(from: max(edge.from, along + gap), to: edge.to))
    }
    return segments
}

/// Точка на кромке мебели.
///
/// - Parameters:
///   - edge: кромка мебели.
///   - t: точка вдоль кромки.
private func pointOnEdge(_ edge: FurnitureEdge, _ t: Double) -> Vec {
    edge.axis == .x ? Vec(x: t, y: edge.line) : Vec(x: edge.line, y: t)
}

/// Направление, в котором враг выходит из-под мебели: от кромки на пол.
///
/// - Parameter edge: кромка мебели.
public func outwardDirection(_ edge: FurnitureEdge) -> Vec {
    if edge.axis == .x { return Vec(x: 0, y: edge.side < 0 ? 1 : -1) }
    return Vec(x: edge.side < 0 ? 1 : -1, y: 0)
}

/// Враг ещё не выбрался из-за кромки.
///
/// - Parameters:
///   - value: координата врага вдоль оси кромки.
///   - edge: кромка мебели.
public func behindEdge(_ value: Double, _ edge: FurnitureEdge) -> Bool {
    edge.side < 0 ? value < edge.line : value > edge.line
}

/// Выбрался ли враг из-за кромки целиком.
///
/// Считается по силуэту, а не по центру: враг выходит из тени мебели, пока
/// от кромки не отойдёт весь его силуэт. Иначе край силуэта остаётся под
/// мебелью, и слой мебели закрывает врага наполовину.
///
/// - Parameters:
///   - value: координата врага вдоль оси кромки.
///   - edge: кромка мебели.
///   - half: полуразмер силуэта врага, px.
public func clearedEdge(_ value: Double, _ edge: FurnitureEdge, _ half: Double) -> Bool {
    edge.side < 0 ? value - half >= edge.line : value + half <= edge.line
}
