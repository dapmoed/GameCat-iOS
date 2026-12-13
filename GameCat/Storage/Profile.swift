import Foundation
import GameCatCore

/**
 Профиль игрока: мета-прогресс между партиями.

 Профиль переживает перезапуск приложения: он хранится в `UserDefaults`.
 В нём три вещи: открытые комнаты, медали за пройденные комнаты и уровни
 постоянных улучшений.
 */
struct Profile: Codable, Equatable {
    /// Сколько медалей заработано. Медали копятся навсегда.
    var medals: Int
    /// Открытые комнаты: идентификаторы комнат (kitchen, pantry, attic).
    var openedRooms: [String]
    /// Уровни постоянных улучшений по идентификатору улучшения ядра.
    var permanentUpgrades: [String: Int]

    var checkpoint: Data?
    var legacyRecord: Int?
    var records: [String: Int]?

    /// Постоянные улучшения, доступные котёнку: пять штук.
    static let permanentUpgradeIDs = PermanentUpgrades.ids

    /// Максимальный уровень постоянного улучшения.
    static func limit(_ id: String) -> Int { PermanentUpgrades.limit(id) }

    /// Цена уровня: первый — 2 медали, второй — 4, третий — 6.
    static func price(forLevel level: Int) -> Int {
        switch level {
        case 0: return 2
        case 1: return 4
        default: return 6
        }
    }

    /// Пустой профиль: кухня открыта, медалей нет, улучшений нет.
    static let empty = Profile(medals: 0, openedRooms: [RoomId.kitchen.rawValue], permanentUpgrades: [:])

    /// Открыта ли комната.
    func isOpened(_ room: RoomId) -> Bool {
        openedRooms.contains(room.rawValue)
    }

    /// Уровень постоянного улучшения.
    func level(of id: String) -> Int {
        permanentUpgrades[id] ?? 0
    }

    /// Можно ли купить следующий уровень улучшения.
    func canBuy(_ id: String) -> Bool {
        let level = level(of: id)
        guard level < Profile.limit(id) else { return false }
        return medals >= Profile.price(forLevel: level)
    }

    /// Покупает следующий уровень улучшения. Возвращает false, если не хватает медалей.
    mutating func buy(_ id: String) -> Bool {
        guard canBuy(id) else { return false }
        let level = level(of: id)
        medals -= Profile.price(forLevel: level)
        permanentUpgrades[id] = level + 1
        return true
    }

    /// Открывает комнату.
    mutating func unlock(_ room: RoomId) {
        guard !openedRooms.contains(room.rawValue) else { return }
        openedRooms.append(room.rawValue)
    }

    /// Начисляет медали за пройденную комнату.
    mutating func addMedals(_ count: Int) {
        medals += min(Int.max - medals, max(0, count))
    }

    /// Уровни постоянных улучшений в виде словаря ядра: они пишутся прямо в партию.
    var coreUpgradeLevels: [String: Int] {
        var levels: [String: Int] = [:]
        for id in Profile.permanentUpgradeIDs {
            let level = level(of: id)
            if level > 0 { levels[id] = level }
        }
        return levels
    }
}

struct RoomReward: Codable, Equatable {
    let room: RoomId
    let medals: Int
    let unlocked: RoomId?

    var caption: String {
        let extra = unlocked.map { " · Доступна комната «" + ROOM_NAMES.name($0) + "»" } ?? ""
        return "Медали +\(medals)" + extra
    }
}

/// Хранится в той же записи, что медали. Один ID партии и не более одной выплаты за комнату.
struct Checkpoint: Codable {
    let version: Int
    let id: UUID
    let state: GameState
    let rewards: [RoomReward]
    let newRecord: Bool

    static func pack(id: UUID, state: GameState, rewards: [RoomReward], newRecord: Bool) throws -> Data {
        try JSONEncoder().encode(Checkpoint(version: 1, id: id, state: state, rewards: rewards, newRecord: newRecord))
    }

    static func read(_ data: Data) throws -> Checkpoint {
        let save = try JSONDecoder().decode(Checkpoint.self, from: data)
        let s = save.state
        s.restoreRoomGeometry()
        guard save.version == 1, s.phase != .menu,
              s.phase != .upgrade || !s.roomOffer.isEmpty,
              Set(save.rewards.map(\.room)).count == save.rewards.count,
              s.stats.wavesCleared == save.rewards.count,
              (0...Campaign.rule(s.wave.room).goal).contains(s.roomFound)
        else { throw CocoaError(.fileReadCorruptFile) }
        return save
    }
}
