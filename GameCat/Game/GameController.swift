import Foundation
import GameCatCore

/**
 Правила партии, ввод, события и экраны.

 Слой игры ничего не рисует сам: он держит состояние ядра, копит время шагами
 по 1/60 с, разбирает нажатия и превращает события партии в звук и эффекты.
 Порядок разбора нажатия и состав событий — как в веб-версии
 (`src/game/input.ts`, `src/game/events.ts`).
 */
final class GameController {
    /// Состояние партии.
    private(set) var state: GameState
    /// Активные эффекты.
    private(set) var effects: [Effect] = []
    /// Открытый экран.
    private(set) var screen: ScreenId = .none
    /// Настройки игрока.
    private(set) var settings: GameSettings
    /// Профиль игрока.
    private(set) var profile: Profile
    /// Лучший результат.
    var record: Int { profile.records?[state.recordKey] ?? 0 }
    private(set) var rewards: [RoomReward] = []
    private(set) var saveFailed = false
    private(set) var runID = UUID()
    private(set) var brokenCheckpoint = false
    private var pendingPoison: (id: Int, until: Double)?
    private var lastHungerSignal: Double?
    private(set) var hungerSignals = 0
    private var lastPurchase: TimeInterval?
    /// Побит ли рекорд в последней партии: экран итога пишет об этом.
    private(set) var isNewRecord: Bool = false

    /// Комната, с которой игрок начинает партию.
    private(set) var startRoom: RoomId = .kitchen

    /// Шаг симуляции, с.
    static let step: Double = 1.0 / 60.0

    /// Стратегия автопилота: осторожная по умолчанию, ядовитых бот не ест.
    var autopilotStrategy: BotStrategy = .careful

    /// Выбирает ли автопилот улучшение сам. Выключается, чтобы снимок экрана
    /// выбора улучшения успел сняться.
    var autoChooseUpgrades: Bool = true

    /// Зерно партии, заданное флагом запуска `-seed N`: проверки должны быть
    /// воспроизводимыми, поэтому партия идёт по фиксированному зерну.
    static var seedByLaunch: UInt32? {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-seed"),
           index + 1 < arguments.count,
           let seed = UInt32(arguments[index + 1]) {
            return seed
        }
        return nil
    }

    /// Сколько раз бот пробует вещь, прежде чем бросить её.
    private let itemAttempts: Int = 2

    /// Вещи, которые бот уже проверил и признал бесполезными.
    private var checkedDecor: Set<Int> = []
    /// Сколько неудачных попыток было у каждой вещи.
    private var itemFailures: [Int: Int] = [:]

    init() {
        settings = Store.loadSettings()
        profile = Store.loadProfile()

        state = createGameState(seed: 1, difficulty: settings.difficulty)
        SoundPlayer.shared.enabled = settings.sound
        screen = .settings
        if let data = profile.checkpoint {
            do {
                let restored = try Checkpoint.read(data)
                runID = restored.id
                state = restored.state
                startRoom = state.startingRoom
                settings.difficulty = state.difficulty
                rewards = restored.rewards
                isNewRecord = restored.newRecord
                switch state.phase {
                case .upgrade: screen = .upgrade
                case .won: screen = .won
                case .lost: screen = .lost
                default: screen = .settings
                }
            } catch { brokenCheckpoint = true }
        }
    }

    func checkpoint() {
        guard state.phase != .menu else { return }
        do {
            profile.checkpoint = try Checkpoint.pack(id: runID, state: state, rewards: rewards, newRecord: isNewRecord)
            saveFailed = !Store.saveProfile(profile)
        } catch { saveFailed = true }
    }

    func returnToMenu() {
        profile.checkpoint = nil
        saveFailed = !Store.saveProfile(profile)
        state = createGameState(seed: 1, difficulty: settings.difficulty)
        effects = []
        screen = .settings
    }

    func toggleGuidance() {
        settings.guidance = !(settings.guidance ?? true)
        Store.saveSettings(settings)
    }

    func toggleEffects() {
        settings.quietEffects = !(settings.quietEffects ?? false)
        Store.saveSettings(settings)
    }

    // MARK: - Партия

    /**
     Начинает партию.

     Уровни постоянных улучшений профиля записываются в `state.upgrades` —
     те же поля, что и у партийных улучшений. Кот получает возраст по комнате
     старта: кухня — котёнок, кладовая — подросток, чердак — взрослый; опыт
     равен порогу этого возраста, партийных улучшений на старте нет.

     - Parameters:
       - difficulty: сложность партии.
       - room: комната, с которой начинаем.
       - seed: зерно партии.
     */
    private func start(difficulty: DifficultyId, room: RoomId, seed: UInt32) {
        runID = UUID()
        brokenCheckpoint = false
        state = newRun(seed: seed, difficulty: difficulty, room: room,
                       permanentUpgrades: profile.coreUpgradeLevels)
        effects = []
        rewards = []
        lastHungerSignal = nil
        hungerSignals = 0
        pendingPoison = nil
        screen = .none
        isNewRecord = false
        checkedDecor = []
        itemFailures = [:]
        checkpoint()
    }

    /**
     Шаг партии: правила, события, звук, эффекты, экраны.

     Правила идут целыми шагами по 1/60 с: дробный остаток отбрасывается,
     как в `advance` ядра.
     */
    func step(dt: Double) {
        // Пауза и экраны останавливают партию: кот не голодает, пока игрок думает.
        guard screen == .none else { return }
        guard state.phase == .intro || state.phase == .fight else { return }

        let age = state.cat.age
        let room = state.wave.room
        let count = Int((dt / STEP).rounded(.down))
        for _ in 0..<count {
            let before = takeSnapshot(state)
            advance(state, STEP)
            for hit in state.hits {
                if hit.method == .bite { play(.bite) }
                if hit.method != .laser {
                    addEffect(&effects, .bite, state.time, x: hit.x, y: hit.y)
                }
            }
            for event in detectEvents(before, state) {
                play(event)
                showEvent(event, state)
            }
            if state.phase != .intro && state.phase != .fight { break }
        }

        if state.cat.age != age {
            addEffect(&effects, .age, state.time, text: GameController.ageText(state.cat.age))
        }
        if state.wave.room != room {
            addEffect(&effects, .room, state.time, text: ROOM_NAMES.name(state.wave.room))
        }

        pruneEffects(&effects, state.time)
        updateScreen()
    }

    // MARK: - Ввод

    /**
     Нажатие игрока в логических координатах.

     Порядок разбора — как в веб-версии: кнопка паузы, кнопка крика, затем
     видимая цель (враг или вещь), затем кот. Промах по пустому полу ничего
     не делает.
     */
    func tap(x: Double, y: Double) {
        // Экран поверх поля: нажатия уходят в панель, а не в партию.
        guard screen == .none else { return }

        guard state.phase == .fight else { return }

        // Видимая цель под точкой: враг или вещь.
        if let target = targetAt(state, x, y) {
            switch target {
            case .enemy(let id): tapEnemy(id)
            case .item(let id): tapItem(id)
            }
            return
        }

        // Нажатие по коту — это крик: так же, как в веб-версии.
        let dx = state.cat.x - x
        let dy = state.cat.y - y
        if jsHypot(dx, dy) <= GameController.catTapRadius {
            yell()
            return
        }

        // Промах по пустому полу ничего не делает.
    }

    /// Нажатие на врага: дальний — бросок клубка, близкий — бросок кота.
    private func tapEnemy(_ id: Int) {
        guard let enemy = state.enemies.first(where: { $0.id == id }) else { return }
        if useBall(state, enemy.id) {
            pendingPoison = nil
            SoundPlayer.shared.play(.throwBall)
            return
        }
        if state.cat.currentTarget == id || state.cat.targetQueue.contains(id) {
            addEffect(&effects, .room, state.time, text: "Цель уже выбрана")
            return
        }
        guard state.cat.targetQueue.count < CAT.queueSize else {
            addEffect(&effects, .room, state.time, text: "Очередь заполнена")
            return
        }
        if ENEMIES.def(enemy.kind).poison != nil,
           pendingPoison?.id != id || (pendingPoison?.until ?? 0) < state.time {
            pendingPoison = (id, state.time + 2)
            addEffect(&effects, .room, state.time, text: "Яд! Нажми ещё раз, чтобы укусить")
            return
        }
        pendingPoison = nil
        effects.removeAll { $0.kind == .room }
        _ = requestTarget(state, enemy.id)
    }

    /// Нажатие на вещь: подбор и разбор награды.
    private func tapItem(_ id: Int) {
        pendingPoison = nil
        guard let item = state.items.first(where: { $0.id == id }) else { return }
        let before = takeSnapshot(state)
        let hunger = state.cat.hunger
        let health = state.cat.health
        let age = state.cat.age

        guard let reward = applyItem(state, id) else {
            addEffect(&effects, .miss, state.time, x: item.x, y: item.y)
            return
        }

        if state.cat.age != age {
            addEffect(&effects, .age, state.time, text: GameController.ageText(state.cat.age))
        }

        SoundPlayer.shared.play(reward.buff != nil ? .buff : .pickup)
        for event in detectEvents(before, state) {
            // Волна закончилась или партия выиграна: это тоже событие со звуком.
            if event == .waveEnd || event == .win {
                play(event)
                showEvent(event, state)
            }
        }

        addEffect(
            &effects,
            reward.buff != nil ? .itemBuff : .pickup,
            state.time,
            x: item.x,
            y: item.y,
            text: pickupText(
                reward,
                hunger: GameController.roundHalfUp(state.cat.hunger - hunger),
                health: GameController.roundHalfUp(state.cat.health - health)
            )
        )
        updateScreen()
    }

    /// Крик кота: оглушает врагов рядом.
    func yell() {
        guard screen == .none, useYell(state) else { return }
        SoundPlayer.shared.play(.yell)
        addEffect(&effects, .yell, state.time, x: state.cat.x, y: state.cat.y)
    }

    /// Автопилот: одно решение бота, превращённое в нажатие.
    func autopilotTap() {
        guard state.phase == .intro || state.phase == .fight || state.phase == .upgrade else { return }

        let actions = botActions(state, autopilotStrategy, TARGET_LIMIT, checkedDecor)
        for action in actions {
            switch action {
            case .target(let enemyId):
                guard let enemy = state.enemies.first(where: { $0.id == enemyId }) else { continue }
                tap(x: enemy.x, y: enemy.y)
                return
            case .item(let itemId):
                guard let item = state.items.first(where: { $0.id == itemId }) else { continue }
                let before = state.stats.itemsUsed
                tap(x: item.x, y: item.y)
                if state.stats.itemsUsed == before {
                    // Вещь не взялась: враг может заслонять её. Сначала убираем врага.
                    itemFailures[itemId, default: 0] += 1
                    if itemFailures[itemId] ?? 0 >= itemAttempts {
                        checkedDecor.insert(itemId)
                    }
                    clearEnemies()
                } else {
                    itemFailures[itemId] = nil
                }
                return
            case .ability(let kind, let enemyId):
                switch kind {
                case .yell:
                    yell()
                    return
                case .ball:
                    guard let id = enemyId,
                          let enemy = state.enemies.first(where: { $0.id == id })
                    else { continue }
                    tap(x: enemy.x, y: enemy.y)
                    return
                case .laser:
                    _ = useLaser(state)
                    return
                }
            case .upgrade(let id):
                // Выбор улучшения автопилотом можно выключить: экран выбора
                // должен успеть сняться для проверки.
                guard autoChooseUpgrades else { return }
                chooseUpgrade(id: id)
                return
            }
        }
    }

    /// Убирает врагов с пути к вещи: как в `scripts/game-play.mjs`.
    private func clearEnemies() {
        for enemy in state.enemies {
            tap(x: enemy.x, y: enemy.y)
        }
    }

    // MARK: - Хуки для отладочных сценариев

    /**
     Начисляет медали профилю.

     Нужно сценарию покупки улучшения: медали выдаются только за пройденные
     комнаты, а чтобы дойти до покупки, не проходя комнату, их надо выдать.
     */
    func grantMedals(_ count: Int) {
        profile.addMedals(count)
        Store.saveProfile(profile)
    }

    /**
     Доводит кота до гибели.

     Нужно сценарию поражения: до гибели кот живёт долго, а проверять надо
     экран поражения и кнопку «Ещё раз».
     */
    func exhaustCat() {
        state.cat.health = 0
        state.cat.hunger = 0
    }

    // MARK: - Экраны

    /// Применяет улучшение и начинает следующую волну.
    func chooseUpgrade(id: String) {
        guard state.phase == .upgrade else { return }
        guard chooseRoomUpgrade(state, id) else { return }
        pendingPoison = nil
        effects = []
        updateScreen()
        checkpoint()
    }

    func selectStartRoom(_ room: RoomId) {
        guard profile.isOpened(room) else { return }
        startRoom = room
    }

    /// Начинает новую партию с текущими настройками.
    func startNewGame() {
        if !profile.isOpened(startRoom) { startRoom = .kitchen }
        let seed = GameController.seedByLaunch ?? UInt32.random(in: 1...UInt32.max)
        start(difficulty: settings.difficulty, room: startRoom, seed: seed)
    }

    /// Открывает меню настроек: партия встаёт на паузу.
    func openSettings() {
        checkpoint()
        screen = .settings
    }

    /// Закрывает экран и снимает партию с паузы.
    func closeScreen() {
        screen = .none
    }

    /// Включает и выключает звук.
    func toggleSound() {
        settings.sound.toggle()
        SoundPlayer.shared.enabled = settings.sound
        Store.saveSettings(settings)
    }

    /// Следующая сложность по кругу: лёгкая → обычная → сложная.
    func cycleDifficulty() {
        settings.difficulty = DIFFICULTIES.next(settings.difficulty)
        // Сложность, сменённая во время партии, действует на неё сразу.
        if state.phase == .intro || state.phase == .fight || state.phase == .upgrade {
            setDifficulty(state, settings.difficulty)
            checkpoint()
        }
        Store.saveSettings(settings)
    }

    /// Покупает уровень постоянного улучшения за медали.
    func buyPermanentUpgrade(id: String) {
        let now = ProcessInfo.processInfo.systemUptime
        if let lastPurchase, now - lastPurchase < 0.4 { return }
        var candidate = profile
        guard candidate.buy(id) else { return }
        saveFailed = !Store.saveProfile(candidate)
        guard !saveFailed else { return }
        lastPurchase = now
        profile = candidate
    }

    /// Какой экран показывать: экран решает сам контроллер.
    private func updateScreen() {
        let previous = screen
        switch state.phase {
        case .upgrade:
            screen = .upgrade
        case .won:
            screen = .won
            finishRun()
        case .lost:
            screen = .lost
            finishRun()
        default:
            // Экран партии закрылся: возвращаемся в поле.
            if screen == .upgrade || screen == .won || screen == .lost { screen = .none }
        }
        if previous != screen && screen != .none {
            effects = []
            checkpoint()
        }
    }

    /// Итог партии и рекорд.
    private func finishRun() {
        let total = scoreBreakdown(state).total
        guard total > Double(record) else { return }
        isNewRecord = true
        profile.records = (profile.records ?? [:]).merging([state.recordKey: Int(total)]) { _, new in new }
    }

    private func rewardRoom(_ room: RoomId) {
        guard !rewards.contains(where: { $0.room == room }) else { return }
        let unlocked = Campaign.unlockAfter(room).flatMap { profile.isOpened($0) ? nil : $0 }
        if let unlocked { profile.unlock(unlocked) }
        let reward = RoomReward(room: room, medals: state.roomMedals, unlocked: unlocked)
        rewards.append(reward)
        profile.addMedals(reward.medals)
    }

    // MARK: - События

    /// Событие партии: как в `src/game/events.ts`.
    private enum GameEvent {
        case pounce
        case bite
        case hurt
        case buff
        case poison
        case waveEnd
        case win
        case lose
        case throwBall
        case yell
        case laser
        case pickup
    }

    /// Снимок состояния перед шагом.
    private struct Snapshot {
        var phase: Phase
        var poisonUntil: Double
        var buffs: Int
        var lungePhase: LungePhase
        var laserCooldown: Double
    }

    private func takeSnapshot(_ state: GameState) -> Snapshot {
        Snapshot(phase: state.phase, poisonUntil: state.cat.poisonUntil,
                 buffs: state.cat.buffs.count, lungePhase: state.cat.lungePhase,
                 laserCooldown: state.cat.laserCooldown)
    }

    /// Какие события произошли между снимком и текущим состоянием.
    private func detectEvents(_ before: Snapshot, _ state: GameState) -> [GameEvent] {
        var events: [GameEvent] = []
        if before.lungePhase == .idle && state.cat.lungePhase == .toTarget { events.append(.pounce) }
        if state.cat.hunger > 0 { lastHungerSignal = nil }
        if state.damageSource == .hunger {
            if state.time - (lastHungerSignal ?? -3) >= 3 {
                lastHungerSignal = state.time
                hungerSignals += 1
                events.append(.hurt)
            }
        } else if state.damageSource != nil {
            events.append(.hurt)
        }
        if state.cat.buffs.count > before.buffs { events.append(.buff) }
        if state.cat.poisonUntil > state.time && before.poisonUntil <= state.time { events.append(.poison) }
        if state.cat.laserCooldown > before.laserCooldown { events.append(.laser) }
        if state.phase == .upgrade && before.phase != .upgrade { events.append(.waveEnd) }
        if state.phase == .won && before.phase != .won { events.append(.win) }
        if state.phase == .lost && before.phase != .lost { events.append(.lose) }
        return events
    }

    /// Играет сигнал события.
    private func play(_ event: GameEvent) {
        switch event {
        case .pounce: SoundPlayer.shared.play(.pounce)
        case .bite: SoundPlayer.shared.play(.bite)
        case .hurt: SoundPlayer.shared.play(.hurt)
        case .buff: SoundPlayer.shared.play(.buff)
        case .poison: SoundPlayer.shared.play(.poison)
        case .waveEnd: SoundPlayer.shared.play(.waveEnd)
        case .win: SoundPlayer.shared.play(.win)
        case .lose: SoundPlayer.shared.play(.lose)
        case .throwBall: SoundPlayer.shared.play(.throwBall)
        case .yell: SoundPlayer.shared.play(.yell)
        case .laser: SoundPlayer.shared.play(.laser)
        case .pickup: SoundPlayer.shared.play(.pickup)
        }
    }

    /// Показывает эффект по событию партии.
    private func showEvent(_ event: GameEvent, _ state: GameState) {
        switch event {
        case .hurt:
            addEffect(&effects, .hurt, state.time, x: state.cat.x, y: state.cat.y)
        case .poison:
            addEffect(&effects, .poison, state.time, x: state.cat.x, y: state.cat.y)
        case .laser:
            if let target = state.cat.laserTarget {
                addEffect(&effects, .laser, state.time, x: target.x, y: target.y)
            }
        case .buff:
            addEffect(&effects, .itemBuff, state.time, x: state.cat.x, y: state.cat.y, text: "Бафф")
        case .waveEnd:
            rewardRoom(state.wave.room)
        case .win:
            addEffect(&effects, .room, state.time, text: "Победа!")
            rewardRoom(state.wave.room)
        case .lose:
            addEffect(&effects, .hurt, state.time, x: state.cat.x, y: state.cat.y, text: "Кот погиб")
        default:
            break
        }
    }

    // MARK: - Мелкие правила

    /// Радиус нажатия по коту, px.
    private static let catTapRadius: Double = 36

    /// Math.round в TS — это floor(x + 0.5).
    private static func roundHalfUp(_ value: Double) -> Double {
        (value + 0.5).rounded(.down)
    }

    /// Надпись о смене возраста.
    private static func ageText(_ age: CatAge) -> String {
        switch age {
        case .kitten: return "Котёнок"
        case .teen: return "Подросток — теперь можно кидать клубок!"
        case .adult: return "Взрослый кот — теперь можно кричать!"
        case .senior: return "Пожилой кот — лазерные глаза!"
        }
    }
}
