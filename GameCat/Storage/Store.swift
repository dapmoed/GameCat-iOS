import Foundation
import GameCatCore

/**
 Настройки игрока: сложность и звук.

 Настройки живут в `UserDefaults` и переживают перезапуск приложения.
 Любое испорченное или незнакомое значение заменяется значением по умолчанию:
 настройки не должны ломать запуск игры.
 */
struct GameSettings: Codable, Equatable {
    /// Сложность партии: выбирается перед стартом.
    var difficulty: DifficultyId
    /// Включён ли звук.
    var sound: Bool
    var guidance: Bool?
    var quietEffects: Bool?

    /// Настройки по умолчанию: обычная сложность, звук включён.
    static let `default` = GameSettings(difficulty: DEFAULT_DIFFICULTY.id, sound: true)
}

/// Хранилище настроек, рекорда и профиля.
enum Store {
    /// Ключ настроек.
    static let settingsKey = "gamecat.settings"
    /// Ключ рекорда.
    static let recordKey = "gamecat.record"
    /// Ключ профиля.
    static let profileKey = "gamecat.profile"

    /// Читает настройки. Испорченные значения заменяются значениями по умолчанию.
    static func loadSettings() -> GameSettings {
        guard let data = UserDefaults.standard.data(forKey: settingsKey),
              let settings = try? JSONDecoder().decode(GameSettings.self, from: data)
        else {
            return .default
        }
        // Сложность проверяется отдельно: enum мог смениться, а значение — нет.
        var repaired = settings
        if !DIFFICULTY_ORDER.all.contains(repaired.difficulty) {
            repaired.difficulty = GameSettings.default.difficulty
        }
        return repaired
    }

    /// Записывает настройки.
    static func saveSettings(_ settings: GameSettings) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: settingsKey)
    }

    static let progressKey = "gamecat.progress"
    private static let backupKey = "gamecat.progress.backup"
    private static let candidateKey = "gamecat.progress.candidate"

    private struct Save: Codable {
        let version: Int
        let profile: Profile
    }

    private struct Header: Decodable { let version: Int }

    private enum Read {
        case valid(Profile)
        case damaged
        case unsupported
    }

    private static func read(_ db: UserDefaults, _ key: String) -> Read {
        guard let data = db.data(forKey: key) else { return .damaged }
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: data) else { return .damaged }
        guard header.version == 1 else { return .unsupported }
        guard let save = try? decoder.decode(Save.self, from: data) else { return .damaged }
        return .valid(repaired(save.profile))
    }

    private static func legacy(_ db: UserDefaults) -> Profile? {
        var result = Profile.empty
        if db.object(forKey: profileKey) != nil {
            guard let data = db.data(forKey: profileKey),
                  (try? JSONDecoder().decode(Header.self, from: data)) == nil,
                  let old = try? JSONDecoder().decode(Profile.self, from: data) else { return nil }
            result = repaired(old)
            if old.level(of: "sense") == 3 { result.addMedals(Profile.price(forLevel: 2)) }
        }
        let record = db.integer(forKey: recordKey)
        if record > 0 { result.legacyRecord = record }
        return result
    }

    /// Неизвестный формат оставляем нетронутым даже при наличии старой копии.
    static func loadProfile(_ db: UserDefaults = .standard) -> Profile {
        if db.object(forKey: progressKey) == nil && db.object(forKey: backupKey) == nil {
            guard let migrated = legacy(db) else { return .empty }
            saveProfile(migrated, db)
            return migrated
        }
        switch read(db, progressKey) {
        case .valid(let profile): return profile
        case .unsupported: return .empty
        case .damaged:
            if case .valid(let backup) = read(db, backupKey) { return backup }
            return .empty
        }
    }

    @discardableResult
    static func saveProfile(_ profile: Profile, _ db: UserDefaults = .standard) -> Bool {
        let previous: Data?
        switch read(db, progressKey) {
        case .unsupported: return false
        case .valid: previous = db.data(forKey: progressKey)
        case .damaged:
            previous = nil
            if db.object(forKey: progressKey) != nil || db.object(forKey: backupKey) != nil {
                guard case .valid = read(db, backupKey) else { return false }
            } else if legacy(db) == nil { return false }
        }
        guard let data = try? JSONEncoder().encode(Save(version: 1, profile: profile)) else { return false }
        db.set(data, forKey: candidateKey)
        defer { db.removeObject(forKey: candidateKey) }
        guard case .valid(let verified) = read(db, candidateKey), verified == profile else { return false }
        if let previous { db.set(previous, forKey: backupKey) }
        else if db.object(forKey: backupKey) == nil { db.set(data, forKey: backupKey) }
        guard case .valid = read(db, backupKey) else { return false }
        db.set(data, forKey: progressKey)
        return db.data(forKey: progressKey) == data
    }

    private static func repaired(_ profile: Profile) -> Profile {
        var result = profile
        result.medals = max(0, profile.medals)
        if !result.isOpened(.kitchen) { result.unlock(.kitchen) }
        // Открытый чердак сам по себе не подтверждает завершение главы.
        if !result.isOpened(.library), let data = profile.checkpoint,
           let saved = try? Checkpoint.read(data), saved.state.phase == .won,
           saved.rewards.contains(where: { $0.room == .attic }) {
            result.unlock(.library)
        }
        result.permanentUpgrades = [:]
        for id in Profile.permanentUpgradeIDs {
            let level = min(Profile.limit(id), profile.level(of: id))
            if level > 0 { result.permanentUpgrades[id] = level }
        }
        return result
    }
}
