import UIKit
import GameCatCore

/// Порядок в записке не меняется при подборе и не совпадает с положением вещей.
final class SearchList: UIControl {
    private let heading = UILabel()
    private var labels = [UILabel]()
    private var goals: [SearchGoal] = []
    private var runID: UUID?
    private var room: RoomId?
    private var count = -1

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = GameStyle.paper
        heading.font = HudLayer.scaledFont(15, limit: 22)
        heading.textColor = GameStyle.ink
        heading.textAlignment = .center
        addSubview(heading)
        accessibilityIdentifier = "searchList"
        isAccessibilityElement = true
        accessibilityLabel = "Список поиска"
        accessibilityTraits = .button
        accessibilityHint = "Открыть крупный список и приостановить игру"
        for index in 0..<15 {
            let label = UILabel()
            label.font = HudLayer.scaledFont(15, limit: 19)
            label.textAlignment = .center
            label.adjustsFontSizeToFitWidth = true
            label.minimumScaleFactor = 0.68
            label.accessibilityIdentifier = "goal.\(index)"
            labels.append(label)
            addSubview(label)
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        heading.frame = CGRect(x: 0, y: 1, width: bounds.width, height: 23)
        let w = (bounds.width - 12) / 3, h = (bounds.height - 28) / 5
        for (i, label) in labels.enumerated() {
            label.frame = CGRect(x: 7 + w * CGFloat(i % 3), y: 24 + h * CGFloat(i / 3),
                                 width: w - 2, height: h)
        }
    }

    func update(_ game: GameController) {
        let state = game.state
        guard runID != game.runID || room != state.wave.room || count != state.roomFound else { return }
        count = state.roomFound
        runID = game.runID
        room = state.wave.room
        goals = state.searchGoals
        heading.text = "Найти в комнате  ·  \(count) из \(goals.count)     ↗"
        accessibilityValue = goals.filter { !$0.found }.map(\.name).joined(separator: ", ")
        for (label, goal) in zip(labels, goals) {
            label.textColor = goal.found ? UIColor(hex: "#426047") : GameStyle.ink
            let title = goal.found ? "✓ " + goal.name : goal.name
            label.attributedText = NSAttributedString(string: title, attributes: [
                .strikethroughStyle: goal.found ? NSUnderlineStyle.single.rawValue : 0
            ])
        }
    }
}
