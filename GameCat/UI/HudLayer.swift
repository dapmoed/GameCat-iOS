import UIKit
import GameCatCore

/// Только системные кнопки перехватывают касание. Поле получает все остальные точки.
final class HudLayer: UIView {
    private let game: GameController
    private let vitals = UILabel()
    private let progress = UILabel()
    private let abilities = UILabel()
    private let message = UILabel()
    private let pause = UIButton(type: .system)
    private let yell = UIButton(type: .system)
    private var poisonSeenAt: Double?
    private var runID: UUID?
    private var region = 0
    private var lastUpdate = -1.0
    private var lastCount = -1

    init(_ game: GameController) {
        self.game = game
        super.init(frame: .zero)
        backgroundColor = GameStyle.ink
        for label in [vitals, progress, abilities, message] {
            label.font = GameStyle.font(15)
            label.textColor = GameStyle.paper
            label.adjustsFontSizeToFitWidth = true
            label.minimumScaleFactor = 0.78
            addSubview(label)
        }
        progress.accessibilityIdentifier = "progress"
        message.accessibilityIdentifier = "notice"
        message.textAlignment = .center
        message.textColor = .white
        message.numberOfLines = 2
        for button in [pause, yell] {
            button.backgroundColor = GameStyle.paper
            button.setTitleColor(GameStyle.ink, for: .normal)
            button.titleLabel?.font = GameStyle.font(15)
            button.layer.cornerRadius = 11
            addSubview(button)
        }
        pause.accessibilityIdentifier = "pause"
        pause.setTitle("Пауза", for: .normal)
        pause.addAction(UIAction { [weak game] _ in game?.openSettings() }, for: .touchUpInside)
        yell.accessibilityIdentifier = "yell"
        yell.addAction(UIAction { [weak game] _ in game?.yell() }, for: .touchUpInside)
        message.isAccessibilityElement = true
        message.accessibilityCustomActions = [
            UIAccessibilityCustomAction(name: "Выбрать следующую область") { [weak self] _ in
                guard let self else { return false }
                self.region = (self.region + 1) % 4
                self.describeRegion()
                return true
            },
            UIAccessibilityCustomAction(name: "Искать в выбранной области") { [weak self] _ in
                guard let self else { return false }
                if let item = self.game.state.items.first(where: { self.area($0) == self.region }) {
                    self.game.tap(x: item.x, y: item.y)
                }
                self.describeRegion()
                return true
            },
            UIAccessibilityCustomAction(name: "Атаковать ближайшего безопасного врага") { [weak game] _ in
                guard let game else { return false }
                let s = game.state
                func distance(_ e: EnemyState) -> Double { jsHypot(e.x - s.cat.x, e.y - s.cat.y) }
                guard let e = s.enemies.filter({ ENEMIES.def($0.kind).poison == nil &&
                    targetAt(s, $0.x, $0.y) == .enemy(id: $0.id)
                }).min(by: { distance($0) < distance($1) }) else { return false }
                game.tap(x: e.x, y: e.y)
                return true
            }
        ]
    }

    private func area(_ item: ItemState) -> Int { (item.x >= 270 ? 1 : 0) + (item.y >= 576 ? 2 : 0) }

    private func describeRegion() {
        let names = ["Слева сверху", "Справа сверху", "Слева снизу", "Справа снизу"]
        let count = game.state.items.filter { area($0) == region }.count
        UIAccessibility.post(notification: .announcement, argument: "\(names[region]). Осталось вещей: \(count)")
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width
        pause.frame = CGRect(x: w - 80, y: 4, width: 72, height: 44)
        yell.frame = CGRect(x: w - 80, y: 52, width: 72, height: 44)
        for (i, label) in [vitals, progress, abilities].enumerated() {
            label.frame = CGRect(x: 10, y: 2 + i * 19, width: Int(w) - 98, height: 19)
        }
        message.frame = CGRect(x: 8, y: 59, width: w - 96, height: 38)
        message.accessibilityLabel = "Поиск на поле"
    }

    func pressPause() { pause.sendActions(for: .touchUpInside) }

    func verifyLayout() -> Bool {
        layoutIfNeeded()
        let visible = subviews.filter { !$0.isHidden }
        return visible.allSatisfy { view in
            bounds.contains(view.frame)
                && (!(view is UIButton) || (view.frame.width >= 44 && view.frame.height >= 44))
                && !visible.contains(where: { $0 !== view && $0.frame.intersects(view.frame) })
        }
    }

    func update() {
        let state = game.state
        if runID == game.runID && lastCount == state.stats.itemsUsed &&
            state.time > lastUpdate && state.time - lastUpdate < 0.09 { return }
        lastUpdate = state.time
        lastCount = state.stats.itemsUsed
        let model = hudModel(state: state)
        let cat = state.cat
        if runID != game.runID { poisonSeenAt = nil; runID = game.runID }
        vitals.text = "♥ \(model.healthText)   🍗 \(model.hungerText)   ★ \(Int(model.xp * 100))%   ·   \(model.score) очк."
        vitals.accessibilityLabel = "Здоровье \(model.healthText), сытость \(model.hungerText), опыт \(Int(model.xp * 100)) процентов, очки \(model.score)"
        progress.text = "\(model.room) \(model.found)/\(model.total) · \(model.foundInRun)/\(model.totalInRun) · \(model.xpText)"
        var status = cat.buffs.filter { $0.until > state.time }.map { buff in
            let name = buff.kind == .haste ? "Разгон" : buff.kind == .full ? "Еда" : "Опыт"
            return "\(name) \(Int(ceil(buff.until - state.time)))"
        }
        if isPoisoned(state) { status.insert("Яд \(Int(ceil(cat.poisonUntil - state.time)))", at: 0) }
        if !model.ballLocked {
            status.insert(model.canBall ? "Клубок ✓" : (cat.ballCooldown > 0 ? "Клубок \(Int(ceil(cat.ballCooldown)))" : "Клубок летит"), at: 0)
        }
        abilities.text = status.joined(separator: " · ")
        yell.isHidden = model.yellLocked
        yell.isEnabled = model.yellReady
        yell.alpha = model.yellReady ? 1 : 0.7
        yell.setTitle(cat.yellCooldown > 0 ? "Мяу \(Int(ceil(cat.yellCooldown)))" : "Мяу!", for: .normal)
        if poisonSeenAt == nil && state.enemies.contains(where: { ENEMIES.def($0.kind).poison != nil }) {
            poisonSeenAt = state.time
        }
        let effects = game.effects
        let pickups = effects.filter { $0.kind == .pickup }
        let important = effects.last { $0.kind == .room } ?? effects.last { $0.kind == .age }
            ?? effects.last { $0.kind == .itemBuff }
        var notice = important?.text ?? (pickups.count > 1 ? "Собрано подряд · \(pickups.count)" : pickups.last?.text)
        if notice == nil && game.settings.guidance != false {
            if let time = poisonSeenAt, state.time - time < 5 { notice = "Знак ! — яд. Дождись клубка." }
            else if state.stats.itemsUsed == 1 { notice = "Нажми на обычного врага, чтобы защитить кота" }
            else { notice = model.hint }
        }
        if let boss = bossState(state), notice?.isEmpty != false {
            notice = "Крыса · \(boss.hp)/\(bossHits()) · Побеждать её необязательно"
        }
        if state.phase == .intro { notice = "Приготовься · \(Int(ceil(state.wave.introTimer)))" }
        message.text = notice ?? ""
        message.accessibilityValue = notice
    }
}
