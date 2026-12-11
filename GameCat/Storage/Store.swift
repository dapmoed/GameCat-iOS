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

    /// Читает рекорд. Испорченное значение считается отсутствием рекорда.
    static func loadRecord() -> Int {
        let value = UserDefaults.standard.integer(forKey: recordKey)
        return value > 0 ? value : 0
    }

    /// Записывает рекорд.
    static func saveRecord(_ record: Int) {
        UserDefaults.standard.set(max(0, record), forKey: recordKey)
    }

    /// Обнуляет рекорд.
    static func clearRecord() {
        UserDefaults.standard.removeObject(forKey: recordKey)
    }

    /// Читает профиль. Испорченный профиль заменяется пустым.
    static func loadProfile() -> Profile {
        guard let data = UserDefaults.standard.data(forKey: profileKey),
              let profile = try? JSONDecoder().decode(Profile.self, from: data)
        else {
            return .empty
        }
        return repaired(profile)
    }

    /// Записывает профиль.
    static func saveProfile(_ profile: Profile) {
        guard let data = try? JSONEncoder().encode(profile) else { return }
        UserDefaults.standard.set(data, forKey: profileKey)
    }

    /// Приводит профиль к допустимому виду: кухня открыта всегда, лишние комнаты и уровни — нет.
    private static func repaired(_ profile: Profile) -> Profile {
        var result = profile
        result.medals = max(0, profile.medals)
        var rooms = Set(profile.openedRooms)
        rooms.insert(RoomId.kitchen.rawValue)
        result.openedRooms = Array(rooms).sorted()

        var upgrades: [String: Int] = [:]
        for id in Profile.permanentUpgradeIDs {
            let level = min(Profile.maxPermanentLevel, max(0, profile.permanentUpgrades[id] ?? 0))
            if level > 0 { upgrades[id] = level }
        }
        result.permanentUpgrades = upgrades
        return result
    }
}
