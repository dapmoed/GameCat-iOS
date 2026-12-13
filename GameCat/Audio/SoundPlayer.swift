import AVFoundation
import Foundation

/**
 Проигрыватель звуков.

 Звуки синтезируются кодом в веб-версии, а здесь лежат готовыми WAV в бандле:
 `Resources/sounds/<id>.wav`, 16 бит, 44,1 кГц. Файлы выгружает скрипт
 `scripts/sound-export.mjs` из веб-репозитория.

 Игра никогда не грузит звук из сети.
 */
final class SoundPlayer {
    /// Единственный проигрыватель приложения.
    nonisolated(unsafe) static let shared = SoundPlayer()

    /// Идентификатор звука: он же имя файла.
    enum SoundID: String, CaseIterable {
        case pounce
        case bite
        case hurt
        case buff
        case poison
        case waveEnd
        case win
        case lose
        case throwBall = "throw"
        case yell
        case laser
        case pickup
    }

    /// Каталог звуков в бандле.
    private static let directory = "sounds"

    private var players: [SoundID: AVAudioPlayer] = [:]
    private var isEnabled = true

    private init() {}

    /// Включён ли звук.
    var enabled: Bool {
        get { isEnabled }
        set {
            isEnabled = newValue
            if !newValue { stopAll() }
        }
    }

    /// Готовит звуки к игре: загружает файлы.
    var count: Int { players.count }
    static func check(missing: SoundID? = nil) -> Int {
        let test = SoundPlayer()
        test.prepare(missing: missing)
        return test.count
    }

    func prepare(missing: SoundID? = nil) {
        players.removeAll()
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, options: [.mixWithOthers])
        try? session.setActive(true)

        for id in SoundID.allCases where id != missing {
            guard let url = Bundle.main.url(
                forResource: id.rawValue,
                withExtension: "wav",
                subdirectory: SoundPlayer.directory
            ) else { continue }
            guard let player = try? AVAudioPlayer(contentsOf: url) else { continue }
            player.prepareToPlay()
            players[id] = player
        }
    }

    /// Играет звук.
    func play(_ id: SoundID) {
        guard isEnabled, let player = players[id] else { return }
        player.currentTime = 0
        player.play()
    }

    /// Останавливает все звуки.
    func stopAll() {
        for player in players.values { player.stop() }
    }
}
