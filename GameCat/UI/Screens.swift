import UIKit
import GameCatCore

enum GameStyle {
    static var ink: UIColor { UIColor(hex: "#492515") }
    static var paper: UIColor { UIColor(hex: "#ffe4bb") }
    static var accent: UIColor { UIColor(hex: "#b74209") }

    static func font(_ size: CGFloat, _ weight: UIFont.Weight = .bold) -> UIFont {
        let font = UIFont.systemFont(ofSize: size, weight: weight)
        return UIFont(descriptor: font.fontDescriptor.withDesign(.rounded) ?? font.fontDescriptor, size: size)
    }
}

/// Панель живёт в точках экрана. При крупном тексте прокручивается только её содержимое.
final class Screens: UIView {
    private enum Page { case home, rooms, goals, profile, options, help, retry, leave, score }
    private var page: Page = .home
    private var confirmingDifficulty = false
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private var buttons: [String: UIButton] = [:]
    private var current: ScreenId?
    private let game: GameController
    private var paused: Bool { game.state.phase == .fight || game.state.phase == .intro }

    init(_ game: GameController) {
        self.game = game
        super.init(frame: .zero)
        backgroundColor = .black.withAlphaComponent(0.35)
        accessibilityViewIsModal = true
        scroll.backgroundColor = GameStyle.paper
        scroll.layer.cornerRadius = 24
        scroll.layer.borderWidth = 3
        scroll.layer.borderColor = GameStyle.ink.cgColor
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.delaysContentTouches = false
        stack.axis = .vertical
        stack.spacing = 10
        addSubview(scroll)
        scroll.addSubview(stack)
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: Screens, _) in
            view.rebuild()
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let safe = bounds.inset(by: safeAreaInsets).insetBy(dx: 18, dy: 12)
        guard safe.width > 80, safe.height > 0 else { return }
        let width = min(safe.width, 420)
        let content = width - 40
        let height = stack.systemLayoutSizeFitting(CGSize(width: content, height: 0),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
        let panel = min(safe.height, height + 44)
        scroll.frame = CGRect(x: safe.midX - width/2, y: safe.midY - panel/2, width: width, height: panel)
        stack.frame = CGRect(x: 20, y: 22, width: content, height: height)
        scroll.contentSize = CGSize(width: width, height: height + 44)
    }

    func sync() {
        guard current != game.screen else { return }
        current = game.screen
        isHidden = game.screen == .none
        if !isHidden { navigate(.home) }
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }

    func press(_ id: String) -> Bool {
        guard !isHidden, let button = buttons[id] else { return false }
        if button.isEnabled { button.sendActions(for: .touchUpInside) }
        return true
    }

    func showGoals() {
        sync()
        navigate(.goals)
    }

    private func navigate(_ next: Page) {
        page = next
        confirmingDifficulty = false
        scroll.contentOffset = .zero
        rebuild()
    }

    private func text(_ string: String, _ size: CGFloat = 17) {
        let label = UILabel()
        label.text = string
        label.textColor = GameStyle.ink
        label.font = UIFontMetrics.default.scaledFont(for: GameStyle.font(size, size > 22 ? .heavy : .semibold))
        label.textAlignment = .center
        label.numberOfLines = 0
        if size > 22 { label.accessibilityTraits.insert(.header) }
        stack.addArrangedSubview(label)
    }

    private func button(_ id: String, _ title: String, primary: Bool = false,
                        enabled: Bool = true, action: @escaping (Screens) -> Void) {
        var config = UIButton.Configuration.filled()
        config.baseBackgroundColor = primary ? GameStyle.accent : GameStyle.ink
        config.baseForegroundColor = .white
        config.cornerStyle = .fixed
        config.background.cornerRadius = 12
        config.title = title
        config.titleAlignment = .center
        config.titleLineBreakMode = .byWordWrapping
        config.contentInsets = .init(top: 10, leading: 9, bottom: 10, trailing: 9)
        config.titleTextAttributesTransformer = .init { attrs in
            var result = attrs
            result.font = UIFontMetrics.default.scaledFont(for: GameStyle.font(primary ? 23 : 17))
            return result
        }
        let button = UIButton(configuration: config)
        button.isEnabled = enabled
        button.accessibilityIdentifier = id == "play" && ScenarioRunner.scenarioByLaunch() == .touches ? "qa.play" : id
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: primary ? 56 : 46).isActive = true
        button.addAction(UIAction { [weak self] _ in
            guard let self, self.game.screen == self.current else { return }
            action(self)
            self.sync()
        }, for: .touchUpInside)
        buttons[id] = button
        stack.addArrangedSubview(button)
    }

    private func rebuild() {
        buttons.removeAll()
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        switch game.screen {
        case .settings: settings()
        case .upgrade:
            text("Комната пройдена", 28)
            text("Найдено \(game.state.roomFound) из \(roomProgress(game.state).total)")
            if let reward = game.rewards.last { text(reward.caption) }
            text("Выбери улучшение до конца партии", 16)
            for id in game.state.roomOffer {
                guard let def = upgradeDef(id) else { continue }
                let level = upgradeLevel(game.state, id) + 1
                button("card." + id, "\(def.name) · ур. \(level)\n\(def.description)") { $0.game.chooseUpgrade(id: id) }
            }
        case .won, .lost: result()
        case .none: break
        }
        if game.saveFailed { text("Не удалось сохранить прогресс. Проверь версию игры.", 15) }
        setNeedsLayout()
    }

    private func settings() {
        switch page {
        case .home where paused:
            text("Пауза", 32)
            text("\(ROOM_NAMES.name(game.state.wave.room)) · \(game.state.roomFound)/\(roomProgress(game.state).total)")
            button("play", "Продолжить", primary: true) { $0.game.closeScreen() }
            controls()
            button("help", "Как играть") { $0.navigate(.help) }
            button("retry", "Начать заново") { $0.navigate(.retry) }
            button("leave", "В меню") { $0.navigate(.leave) }
        case .home:
            let library = AssetLibrary.shared
            if let image = library.image(library.catPath(age: .kitten, pose: .sit)) {
                let icon = UIImageView(image: UIImage(cgImage: image))
                icon.contentMode = .scaleAspectFit
                icon.layer.magnificationFilter = .nearest
                icon.heightAnchor.constraint(equalToConstant: 92).isActive = true
                stack.addArrangedSubview(icon)
            }
            text("GameCat", 42)
            text("Найди 15 вещей из списка", 16)
            if game.brokenCheckpoint { text("Не удалось открыть партию. Профиль сохранён.", 15) }
            button("play", "Играть", primary: true) { $0.game.startNewGame() }
            button("rooms", "Комната · " + ROOM_NAMES.name(game.startRoom)) { $0.navigate(.rooms) }
            button("profile", "Профиль") { $0.navigate(.profile) }
            button("options", "Настройки") { $0.navigate(.options) }
            button("help", "Как играть") { $0.navigate(.help) }
        case .goals:
            text("Список поиска", 26)
            button("continue", "Продолжить поиск", primary: true) { $0.game.closeScreen() }
            for goal in game.state.searchGoals {
                text((goal.found ? "✓ Найдено · " : "") + goal.name)
            }
        case .rooms:
            text("Начать с комнаты", 27)
            for room in RoomId.allCases {
                if room == .kitchen { text("Глава 1 · Дом") }
                if room == .library { text("Глава 2 · Новое крыло") }
                let open = game.profile.isOpened(room)
                let name = ROOM_NAMES.name(room)
                let count = Campaign.route(from: room).reduce(0) { $0 + $1.goal }
                let suffix = open ? "\(count) вещей" : "закрыта"
                button("room." + room.rawValue, "\(name) · \(suffix)", primary: game.startRoom == room,
                       enabled: open) { panel in
                    panel.game.selectStartRoom(room)
                    panel.rebuild()
                }
            }
            text("Следующая комната откроется после сбора всех вещей в предыдущей.", 15)
            back()
        case .options:
            text("Настройки", 28)
            controls()
            back()
        case .profile:
            text("Медали · \(game.profile.medals)", 28)
            text("Улучшения действуют со следующей партии", 16)
            let effects = ["health": "+20 к здоровью", "stomach": "+20 к сытости", "paws": "+15% к скорости прыжка",
                           "hide": "−12% урона от укусов", "sense": "Подсказка на 3 с раньше"]
            for id in Profile.permanentUpgradeIDs {
                let level = game.profile.level(of: id)
                let maxLevel = Profile.limit(id)
                let title = "\(upgradeDef(id)?.name ?? id) · \(level)/\(maxLevel)"
                let price = Profile.price(forLevel: level)
                let subtitle = level == maxLevel ? "Максимум" : "\(effects[id] ?? "") · Цена \(price)"
                button("buy." + id, title + "\n" + subtitle, enabled: game.profile.canBuy(id)) {
                    $0.game.buyPermanentUpgrade(id: id)
                    $0.rebuild()
                }
            }
            if let old = game.profile.legacyRecord { text("Прежний рекорд · \(old)") }
            back()
        case .help:
            text("Как играть", 28)
            text("Найди 15 вещей из списка под сценой. Нажми на список, чтобы рассмотреть его на паузе. Убранные вещи зачёркиваются. Остальные предметы остаются на месте. После долгого поиска появится контур одной цели.")
            text("Нажми на врага для прыжка. Клубок летит в отмеченных дальних врагов. Знак ! предупреждает о яде. Не подтверждай укус, дождись клубка.")
            text("Мяу оглушает врагов рядом. Кот взрослеет с опытом и учится стрелять лазером автоматически.")
            button("guidance", (game.settings.guidance ?? true) ? "Пропустить обучение" : "Повторить обучение") {
                $0.game.toggleGuidance()
                $0.rebuild()
            }
            back()
        case .leave, .retry:
            let retry = page == .retry
            text(retry ? "Начать заново?" : "Выйти в меню?", 26)
            text("Прогресс текущей партии будет потерян. Медали и открытые комнаты останутся.")
            button("cancel", "Отмена", primary: true) { $0.navigate(.home) }
            button("confirm", retry ? "Начать заново" : "Выйти") {
                if retry { $0.game.startNewGame() }
                else { $0.game.returnToMenu(); $0.navigate(.home) }
            }
        case .score: break
        }
    }

    private func controls() {
        let next = DIFFICULTIES.next(game.settings.difficulty)
        let medals = min(game.state.roomMedals, Campaign.medals(next))
        let title = confirmingDifficulty
            ? "Применить «\(DIFFICULTIES.name(next))»? Медали +\(medals)"
            : "Сложность · \(DIFFICULTIES.name(game.settings.difficulty))"
        button("difficulty", title) {
            if $0.paused && !$0.confirmingDifficulty { $0.confirmingDifficulty = true }
            else { $0.game.cycleDifficulty(); $0.confirmingDifficulty = false }
            $0.rebuild()
        }
        button("sound", game.settings.sound ? "Звук включён" : "Звук выключен") {
            $0.game.toggleSound()
            $0.rebuild()
        }
        button("effects", game.settings.quietEffects == true ? "Эффекты снижены" : "Обычные эффекты") {
            $0.game.toggleEffects()
            $0.rebuild()
        }
    }

    private func back() { button("back", "Назад") { $0.navigate(.home) } }

    private func result() {
        let s = game.state
        let score = scoreBreakdown(s)
        if page == .score {
            text("Подсчёт очков", 27)
            for (name, value) in [("Враги", score.enemies), ("Находки", score.items), ("Комнаты", score.waves),
                                  ("Бонусы", score.bonus), ("Штраф за яд", score.penalty)] {
                text("\(name) · \(Int(value))")
            }
            text("Всего · \(Int(score.total))", 25)
            text("За врагов до 150 очков в комнате. После 3 секунд награда уменьшается, через 12 секунд она равна нулю.", 16)
            back()
            return
        }
        text(game.screen == .won ? "Победа!" : "Поражение", 33)
        let progress = roomProgress(s)
        text("\(ROOM_NAMES.name(s.wave.room)) · Найдено \(progress.foundInRun)/\(progress.totalInRun)")
        if let cause = s.stats.deathCause {
            let tip: String
            switch cause {
            case .poison: tip = "Дождись клубка и бей ядовитых издалека."
            case .hunger: tip = "Лови обычных мышей, чтобы пополнить сытость."
            case .bites: tip = "Нажимай на врагов, пока они не добрались до кота."
            }
            text("Причина — \(cause.rawValue). \(tip)", 16)
        }
        text("\(Int(score.total)) очков", 28)
        text("Медали за партию +\(game.rewards.reduce(0) { $0 + $1.medals })")
        let mode = s.mixedDifficulty == true ? "Смешанная" : DIFFICULTIES.name(s.difficulty)
        text("\(ROOM_NAMES.name(s.startingRoom)) · \(mode)", 15)
        text(game.isNewRecord ? "Новый рекорд · \(game.record)" : "Рекорд · \(game.record)")
        if game.screen == .won, let room = Campaign.unlockAfter(s.wave.room), game.profile.isOpened(room) {
            button("nextChapter", "Дальше · " + ROOM_NAMES.name(room), primary: true) {
                $0.game.selectStartRoom(room)
                $0.game.startNewGame()
            }
        }
        button("again", "Ещё раз", primary: true) { $0.game.startNewGame() }
        button("score", "Как начислены очки") { $0.navigate(.score) }
        button("menu", "В меню") { $0.game.returnToMenu() }
    }
}
