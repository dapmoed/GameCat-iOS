import Foundation

/// Независимые от SpriteKit маски. Маски 540×768 располагаются ниже y=192.
public struct RoomArtwork: Sendable {
    public struct Part: Decodable, Sendable {
        public let key: String
        public let x, y: Int
    }
    public struct Object: Decodable, Sendable {
        public let key, parent, name: String
        public let x, y, left, top: Int
    }
    private struct Layout: Decodable {
        let items: [Object]
        let parts, decor: [Part]
        let lanes: [Double]
    }

    public let room: RoomId
    public let directory: URL
    public let items: [Object]
    public let parts, decor: [Part]
    public let exits: [FurnitureEdge]
    private let hit, cover: Data

    private init?(room: RoomId, folder: String? = nil) {
        guard let url = Bundle.module.resourceURL?.appendingPathComponent("Scenes/" + (folder ?? room.rawValue)) else { return nil }
        guard let data = try? Data(contentsOf: url.appendingPathComponent("scene.json")),
              let layout = try? JSONDecoder().decode(Layout.self, from: data),
              layout.items.count >= Campaign.rule(room).goal, layout.lanes.count == 3,
              let hit = try? Data(contentsOf: url.appendingPathComponent("hit.bin")),
              let cover = try? Data(contentsOf: url.appendingPathComponent("cover.bin")),
              hit.count == 540 * 768, cover.count == hit.count else { return nil }
        self.room = room
        directory = url
        self.hit = hit
        self.cover = cover
        items = layout.items
        parts = layout.parts
        decor = layout.decor
        let l = layout.lanes
        exits = [FurnitureEdge(axis: .y, line: l[0], side: -1, from: l[2], to: 914),
                 FurnitureEdge(axis: .y, line: l[1], side: 1, from: l[2], to: 914),
                 FurnitureEdge(axis: .x, line: l[2], side: -1, from: l[0], to: l[1])]
    }

    private static let catalog = Dictionary(uniqueKeysWithValues: RoomId.allCases.compactMap { room in
        RoomArtwork(room: room).map { (room, $0) }
    })

    private static let kitchenB = RoomArtwork(room: .kitchen, folder: "kitchenB")

    public static func load(_ room: RoomId, alternate: Bool = false) -> RoomArtwork? {
        if alternate && room == .kitchen { return kitchenB }
        return catalog[room]
    }

    private func offset(_ x: Double, _ y: Double) -> Int? {
        guard x >= 0, y >= 192, x < 540, y < 960 else { return nil }
        return (Int(y) - 192) * 540 + Int(x)
    }

    public func occludes(_ x: Double, _ y: Double) -> Bool {
        guard let i = offset(x,y) else { return false }
        return cover[i] != 0
    }

    public func object(_ x: Double, _ y: Double) -> Object? {
        guard let i = offset(x,y) else { return nil }
        let index = Int(hit[i]) - 1
        return items.indices.contains(index) ? items[index] : nil
    }
}

extension GameState {
    public var artwork: RoomArtwork? {
        if legacyRoom == wave.room { return nil }
        guard (sceneVersion ?? 0) >= 1 || !Campaign.legacyRooms.contains(wave.room) else { return nil }
        return RoomArtwork.load(wave.room, alternate: sceneVersion == 2 && seed.isMultiple(of: 2))
    }
}

public struct SearchGoal: Equatable, Sendable {
    public let key: String
    public let name: String
    public let found: Bool
}

extension GameState {
    public var homeY: Double { artwork?.restY ?? SCREEN.catY }
}

extension RoomArtwork {
    public var restY: Double {
        switch room {
        case .kitchen: return 720
        case .pantry: return 844
        case .attic: return 810
        case .library: return 764
        case .workshop: return 857
        case .greenhouse: return 864
        }
    }

}

extension GameState {
    public var searchGoals: [SearchGoal] {
        let art = artwork
        return (searchKeys ?? FINDS.roomFinds[wave.room] ?? []).compactMap { key in
            guard let name = art?.items.first(where: { $0.key == key })?.name ?? FINDS.def(key)?.name else { return nil }
            return SearchGoal(key: key, name: name, found: !items.contains { ($0.objectKey ?? $0.kind) == key })
        }
    }
}

extension GameState {
    /// В 9af0510 только кухня имела маски. Оставшиеся старые предметы
    /// нужно доиграть на исходной картинке с круглыми зонами касания.
    public func restoreRoomGeometry() {
        if sceneVersion == 1, wave.room != .kitchen, Campaign.legacyRooms.contains(wave.room),
           searchKeys == nil, items.allSatisfy({ $0.objectKey == nil }) {
            legacyRoom = wave.room
        }
    }
}
