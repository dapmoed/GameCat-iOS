import Foundation
import ImageIO
import os
import SpriteKit
import GameCatCore

/**
 Загрузка пакета картинок.

 Пакет `Resources/art` — это новое художественное оформление игры: комнаты,
 кот, враги, вещи, находки и обманки. Манифест рядом перечисляет файлы, их
 размеры в пикселях сетки и опорные точки.

 Модуль превращает манифест в то, чем удобно пользоваться игре: по игровому
 ID (возраст кота, вид врага, вид находки, комната) отдаёт текстуру.
 Пути — те же строки, что в манифесте: `sprites/...`.
 */

/** Один кадр пакета: путь, размер и опорная точка. */
struct ManifestFrame: Decodable {
    let png: String
    let size: [Int]
    let pivot: [Int]
    let contentBox: [Int]
    let id: String?
    let name: String?
}

/** Возраст кота в манифесте. */
struct ManifestCat: Decodable {
    let id: String
    let name: String
    let frames: [ManifestFrame]
}

/** Вид врага в манифесте. */
struct ManifestEnemy: Decodable {
    let id: String
    let name: String
    let frames: [ManifestFrame]
}

/** Предмет в манифесте: базовый файл и варианты под комнаты. */
struct ManifestItem: Decodable {
    let id: String
    let png: String
    let size: [Int]
    let pivot: [Int]
    let contentBox: [Int]
    let variants: [ManifestFrame]?
}

/** Находка: свой вид, свой файл и свой контур для наведения. */
struct ManifestFind: Decodable {
    let id: String
    let name: String
    let room: String
    let png: String
    let size: [Int]
    let pivot: [Int]
    let contentBox: [Int]
    let variant: ManifestFrame?
    let outline: ManifestFrame
}

/** Бытовой силуэт из пакета арта и его контур. */
struct ManifestFurnitureItem: Decodable {
    let id: String
    let png: String
    let size: [Int]
    let pivot: [Int]
    let contentBox: [Int]
    let outline: ManifestFrame
}

/** Мелочь: клубок, знаки, блик, звёзды оглушения. */
struct ManifestExtra: Decodable {
    let png: String
    let size: [Int]
    let pivot: [Int]
    let contentBox: [Int]
}

/** Комната в манифесте. */
struct ManifestRoom: Decodable {
    let id: String
    let name: String
    let png: String
    let size: [Int]
    let pivot: [Int]
    let contentBox: [Int]
    let props: ManifestFrame?
    let decoys: [ManifestFrame]
}

/// Манифест пакета арта.
struct Manifest: Decodable {
    let logicalSize: [Int]
    let filter: String
    let cats: [ManifestCat]
    let enemies: [ManifestEnemy]
    let items: [ManifestItem]
    let finds: [ManifestFind]
    let furnitureItems: [ManifestFurnitureItem]
    let extras: [ManifestExtra]
    let rooms: [ManifestRoom]
}

/// Позы кота: те же, что в игре.
enum CatPose: String, CaseIterable {
    case sit
    case pounce
    case bite
    case yell
    case laser
    case hurt
    case sad
}

/// Состояния врага в пакете.
enum EnemySpriteState: String {
    case active
    case stunned
}

/// Мелочь пакета: что именно нужно игре.
enum ExtraAsset: String, CaseIterable {
    case yarn = "sprites/extras/yarn.png"
    case skull = "sprites/extras/skull.png"
    case bolt = "sprites/extras/bolt.png"
    case stunStars = "sprites/extras/stun-stars.png"
    case glint = "sprites/extras/item-glint.png"
}

/**
 Библиотека картинок: манифест плюс загруженные текстуры.

 Загрузка идёт до начала партии: сначала читается манифест, потом грузятся
 все файлы, которые он перечисляет. Ничего не грузится из сети.
 */
final class AssetLibrary {
    /// Единственная библиотека приложения.
    @MainActor private(set) static var shared = AssetLibrary()

    /// Каталог ресурсов в бандле.
    static let resourceDirectory = "art"
    /// Каталог пакета арта внутри ресурсов.
    static let artDirectory = "art"

    private var manifest: Manifest?
    private var textures: [String: SKTexture] = [:]
    private var images: [String: CGImage] = [:]
    private var pivots: [String: CGPoint] = [:]
    private var catFrames: [String: [String: String]] = [:]
    private var enemyFrames: [String: [String: String]] = [:]
    private var items: [String: ManifestItem] = [:]
    private var finds: [String: ManifestFind] = [:]
    private var furnitureItems: [String: ManifestFurnitureItem] = [:]
    private var rooms: [String: ManifestRoom] = [:]

    /// Масштаб сетки арта к логическим точкам игры.
    private(set) var scale: CGFloat = 2

    /// Готов ли пакет к игре.
    var isLoaded: Bool { manifest != nil }

    /// Число загруженных файлов.
    var loadedCount: Int { textures.count }

    private init() {}

    /// Загрузить пакет целиком до публикации. При ошибке исходная библиотека остаётся доступной.
    @MainActor
    static func install(missing: String? = nil, invalidItem: URL? = nil, audit: Bool = false) throws -> Int {
        let candidate = AssetLibrary()
        let count = try candidate.load(missing: missing, invalidItem: invalidItem, audit: audit)
        shared = candidate
        return count
    }

    private static let extras = Set([ExtraAsset.glint.rawValue, ExtraAsset.stunStars.rawValue])

    private static func read(_ url: URL, audit: Bool) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: CFDictionary? = audit ? [kCGImageSourceShouldCacheImmediately: true] as CFDictionary : nil
        return CGImageSourceCreateImageAtIndex(source, 0, options)
    }

    private func validateRooms(missing: String?, invalidItem: URL?) throws -> Int {
        var paths = [URL]()
        for room in RoomId.allCases {
            for alternate in (room == .kitchen ? [false, true] : [false]) {
                guard let art = RoomArtwork.load(room, alternate: alternate) else {
                    throw AssetError.fileNotFound(room.rawValue)
                }
                let keys = ["floor"] + (art.parts + art.decor).map(\.key)
                    + art.items.flatMap { ["item-" + $0.key, "shadow-" + $0.key, "hint-" + $0.key] }
                for key in keys {
                    guard key != missing else { throw AssetError.fileNotFound(key) }
                    let path = art.directory.appendingPathComponent(key + ".png")
                    paths.append(key.hasPrefix("item-") ? invalidItem ?? path : path)
                }
            }
        }
        // Независимое декодирование не обращается к SpriteKit. Одновременно в памяти
        // не больше четырёх проверяемых картинок. Публикация остаётся на MainActor.
        let files = paths
        let workers = min(4, ProcessInfo.processInfo.activeProcessorCount)
        let failure = OSAllocatedUnfairLock<URL?>(initialState: nil)
        DispatchQueue.concurrentPerform(iterations: workers) { worker in
            for index in stride(from: worker, to: files.count, by: workers) {
                guard failure.withLock({ $0 == nil }) else { return }
                let url = files[index]
                let valid = autoreleasepool {
                    guard let image = Self.read(url, audit: true) else { return false }
                    return image.width > 0 && image.height > 0
                }
                if !valid {
                    failure.withLock { $0 = url }
                    return
                }
            }
        }
        if let url = failure.withLock({ $0 }) { throw AssetError.fileNotFound(url.lastPathComponent) }
        return files.count
    }

    /// Загружает манифест и все картинки пакета.
    /// - Returns: число загруженных файлов.
    @discardableResult
    private func load(missing: String?, invalidItem: URL?, audit: Bool) throws -> Int {
        guard let url = Bundle.main.url(
            forResource: "manifest",
            withExtension: "json",
            subdirectory: AssetLibrary.artDirectory
        ) else {
            throw AssetError.manifestNotFound
        }

        let data = try Data(contentsOf: url)
        let manifest = try JSONDecoder().decode(Manifest.self, from: data)
        let roomCount = try validateRooms(missing: missing, invalidItem: invalidItem)

        if manifest.logicalSize.count == 2, manifest.logicalSize[0] > 0 {
            scale = CGFloat(Logical.width) / CGFloat(manifest.logicalSize[0])
        }

        // Каталоги: путь → опорная точка.
        var pivots: [String: CGPoint] = [:]
        for cat in manifest.cats {
            var frames: [String: String] = [:]
            for frame in cat.frames {
                remember(frame, in: &pivots)
                if let id = frame.id { frames[id] = frame.png }
            }
            catFrames[cat.id] = frames
        }
        for enemy in manifest.enemies {
            var frames: [String: String] = [:]
            for frame in enemy.frames {
                remember(frame, in: &pivots)
                if let id = frame.id { frames[id] = frame.png }
            }
            enemyFrames[enemy.id] = frames
        }
        for item in manifest.items {
            remember(item, in: &pivots)
            for variant in item.variants ?? [] { remember(variant, in: &pivots) }
            items[item.id] = item
        }
        for find in manifest.finds {
            remember(find, in: &pivots)
            remember(find.outline, in: &pivots)
            if let variant = find.variant { remember(variant, in: &pivots) }
            finds[find.id] = find
        }
        for item in manifest.furnitureItems {
            remember(item, in: &pivots)
            remember(item.outline, in: &pivots)
            furnitureItems[item.id] = item
        }
        for extra in manifest.extras { remember(extra, in: &pivots) }
        for room in manifest.rooms {
            remember(room, in: &pivots)
            for decoy in room.decoys { remember(decoy, in: &pivots) }
            if let props = room.props { remember(props, in: &pivots) }
            rooms[room.id] = room
        }
        self.pivots = pivots

        // Текстуры.
        var textures: [String: SKTexture] = [:]
        for path in pivots.keys {
            guard missing != path,
                  let url = Bundle.main.url(forResource: path, withExtension: nil, subdirectory: AssetLibrary.artDirectory),
                  let cgImage = Self.read(url, audit: audit) else {
                if Self.extras.contains(path), !audit { continue }
                throw AssetError.fileNotFound(path)
            }
            let texture = SKTexture(cgImage: cgImage)
            texture.filteringMode = .nearest
            textures[path] = texture
            images[path] = cgImage
        }
        self.textures = textures

        self.manifest = manifest
        return textures.count + roomCount
    }

    // MARK: - Кадры по игровому ID

    /// Файл кадра кота: по возрасту и позе.
    func catPath(age: CatAge, pose: CatPose) -> String? {
        catFrames[age.rawValue]?[pose.rawValue]
    }

    /// Файл врага: по виду и состоянию.
    func enemyPath(kind: EnemyKind, state: EnemySpriteState) -> String? {
        enemyFrames[kind.rawValue]?[state.rawValue]
    }

    /// Файл предмета: вариант под комнату, если он есть, иначе базовый.
    func itemPath(kind: ItemKind, room: RoomId) -> String? {
        guard let item = items[kind.rawValue] else { return nil }
        let variant = item.variants?.first { $0.id == room.rawValue }
        return variant?.png ?? item.png
    }

    /// Файл находки: вид вещи в цветах своей комнаты.
    func findPath(kind: String) -> String? {
        guard let find = finds[kind] else { return nil }
        return find.variant?.png ?? find.png
    }

    /// Файл контура находки для наведения.
    func findOutlinePath(kind: String) -> String? {
        finds[kind]?.outline.png
    }

    /// Файл вещи на мебели или её отдельного контура.
    func furnitureItemPath(sprite: ItemSprite, outline: Bool = false) -> String? {
        guard let item = furnitureItems[sprite.rawValue] else { return nil }
        return outline ? item.outline.png : item.png
    }

    /// Файл комнаты.
    func roomPath(room: RoomId) -> String? {
        rooms[room.rawValue]?.png
    }

    /// Файл слоя мебели комнаты.
    func roomPropsPath(room: RoomId) -> String? {
        rooms[room.rawValue]?.props?.png
    }

    /// Файл обманки комнаты.
    func decoyPath(room: RoomId, variant: Int) -> String? {
        guard let decoys = rooms[room.rawValue]?.decoys, decoys.indices.contains(variant) else { return nil }
        return decoys[variant].png
    }

    /// Сколько видов обманок в комнате.
    func decoyCount(room: RoomId) -> Int {
        rooms[room.rawValue]?.decoys.count ?? 0
    }

    // MARK: - Текстуры

    /// Текстура по пути манифеста.
    func texture(_ path: String?) -> SKTexture? {
        guard let path else { return nil }
        return textures[path]
    }

    /// Картинка файла по пути манифеста: нужна для обрезки мебели.
    func image(_ path: String?) -> CGImage? {
        guard let path else { return nil }
        return images[path]
    }

    /// Опорная точка файла в логических точках игры.
    func pivot(_ path: String?) -> CGPoint {
        guard let path, let point = pivots[path] else { return .zero }
        return CGPoint(x: point.x * scale, y: point.y * scale)
    }

    /// Размер файла в логических точках игры.
    func size(_ path: String?) -> CGSize {
        guard let path, let size = manifestSize(path) else { return .zero }
        return CGSize(width: size.width * scale, height: size.height * scale)
    }

    private var frameSizes: [String: CGSize] = [:]

    private func manifestSize(_ path: String) -> CGSize? {
        frameSizes[path]
    }

    private func remember(_ frame: ManifestFrame, in pivots: inout [String: CGPoint]) {
        pivots[frame.png] = CGPoint(x: Double(frame.pivot.first ?? 0), y: Double(frame.pivot.last ?? 0))
        frameSizes[frame.png] = CGSize(width: Double(frame.size.first ?? 0), height: Double(frame.size.last ?? 0))
    }

    private func remember(_ item: ManifestItem, in pivots: inout [String: CGPoint]) {
        pivots[item.png] = CGPoint(x: Double(item.pivot.first ?? 0), y: Double(item.pivot.last ?? 0))
        frameSizes[item.png] = CGSize(width: Double(item.size.first ?? 0), height: Double(item.size.last ?? 0))
    }

    private func remember(_ find: ManifestFind, in pivots: inout [String: CGPoint]) {
        pivots[find.png] = CGPoint(x: Double(find.pivot.first ?? 0), y: Double(find.pivot.last ?? 0))
        frameSizes[find.png] = CGSize(width: Double(find.size.first ?? 0), height: Double(find.size.last ?? 0))
    }

    private func remember(_ item: ManifestFurnitureItem, in pivots: inout [String: CGPoint]) {
        pivots[item.png] = CGPoint(x: Double(item.pivot.first ?? 0), y: Double(item.pivot.last ?? 0))
        frameSizes[item.png] = CGSize(width: Double(item.size.first ?? 0), height: Double(item.size.last ?? 0))
    }

    private func remember(_ extra: ManifestExtra, in pivots: inout [String: CGPoint]) {
        pivots[extra.png] = CGPoint(x: Double(extra.pivot.first ?? 0), y: Double(extra.pivot.last ?? 0))
        frameSizes[extra.png] = CGSize(width: Double(extra.size.first ?? 0), height: Double(extra.size.last ?? 0))
    }

    private func remember(_ room: ManifestRoom, in pivots: inout [String: CGPoint]) {
        pivots[room.png] = CGPoint(x: Double(room.pivot.first ?? 0), y: Double(room.pivot.last ?? 0))
        frameSizes[room.png] = CGSize(width: Double(room.size.first ?? 0), height: Double(room.size.last ?? 0))
    }
}

/// Ошибки загрузки пакета картинок.
enum AssetError: Error {
    case manifestNotFound
    case fileNotFound(String)
}
