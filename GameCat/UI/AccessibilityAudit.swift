import UIKit

/**
 Проверки доступности на настоящем интерфейсе.

 Аудит идёт по живой иерархии view: смотрит подписи интерактивных элементов,
 минимальную площадь касания, границы экрана, произнесённые подписи списка
 поиска и набор пользовательских действий. Результат возвращается строками,
 чтобы сценарий записал их в общий отчёт.

 Вызывается сценарием `accessibility` на физическом iPhone и в симуляторе.
 */
@MainActor
enum AccessibilityAudit {
    /// Строка отчёта и признак успеха.
    struct Line {
        let text: String
        let ok: Bool
    }

    /// Минимальная сторона area касания по Human Interface Guidelines, pt.
    static let minimumTarget: CGFloat = 44

    /// Текущие настройки доступности устройства.
    static func stateLine() -> Line {
        let voice = UIAccessibility.isVoiceOverRunning
        let motion = UIAccessibility.isReduceMotionEnabled
        let size = UIApplication.shared.preferredContentSizeCategory.rawValue
        return Line(text: "состояние: VoiceOver \(voice ? "включён" : "выключен"), "
                        + "уменьшение движения \(motion ? "включено" : "выключено"), "
                        + "размер текста \(size)", ok: true)
    }

    /// Полный набор проверок по иерархии view.
    static func lines(in root: UIView) -> [Line] {
        var result: [Line] = [stateLine()]

        var interactive: [UIView] = []
        collect(in: root, into: &interactive)

        var unlabeled: [String] = []
        var small: [String] = []
        var outside: [String] = []
        for view in interactive {
            let name = view.accessibilityIdentifier ?? String(describing: type(of: view))
            let label = view.accessibilityLabel ?? title(of: view)
            if (label ?? "").trimmingCharacters(in: .whitespaces).isEmpty { unlabeled.append(name) }
            if view.bounds.width < minimumTarget || view.bounds.height < minimumTarget {
                small.append("\(name) \(Int(view.bounds.width))×\(Int(view.bounds.height))")
            }
            if let window = view.window {
                let frame = view.convert(view.bounds, to: window)
                if !window.bounds.contains(frame) { outside.append(name) }
            }
        }

        result.append(Line(text: unlabeled.isEmpty
            ? "у всех \(interactive.count) интерактивных элементов есть подписи"
            : "нет подписи у: \(unlabeled.joined(separator: ", "))", ok: unlabeled.isEmpty))
        result.append(Line(text: small.isEmpty
            ? "площадь касания не меньше \(Int(minimumTarget)) pt"
            : "малая площадь касания: \(small.joined(separator: ", "))", ok: small.isEmpty))
        result.append(Line(text: outside.isEmpty
            ? "интерактивные элементы внутри экрана"
            : "вне экрана: \(outside.joined(separator: ", "))", ok: outside.isEmpty))

        result.append(contentsOf: listLines(in: root))
        result.append(contentsOf: customActionLines(in: root))
        result.append(contentsOf: textLines(in: root))
        return result
    }

    /// Размеры шрифтов интерфейса: они должны следовать системной настройке.
    private static func textLines(in root: UIView) -> [Line] {
        let named = ["notice": "подсказка", "progress": "счётчик", "searchList": "список поиска"]
        var sizes: [String] = []
        for (identifier, title) in named.sorted(by: { $0.key < $1.key }) {
            guard let view = find(root, identifier: identifier) else { continue }
            let label = view as? UILabel
            let size = label?.font.pointSize ?? (view as? UIButton)?.titleLabel?.font.pointSize ?? 0
            if size > 0 { sizes.append("\(title) \(Int(size)) pt") }
        }
        guard !sizes.isEmpty else { return [Line(text: "нет текста для замера", ok: false)] }
        return [Line(text: "шрифт интерфейса: \(sizes.joined(separator: ", "))", ok: true)]
    }

    /// Список поиска должен называть оставшиеся цели и оставаться нажатым.
    private static func listLines(in root: UIView) -> [Line] {
        guard let list = find(root, identifier: "searchList") else {
            return [Line(text: "нет списка поиска", ok: false)]
        }
        let value = list.accessibilityValue ?? ""
        let label = list.accessibilityLabel ?? ""
        let spoken = !value.isEmpty && !label.isEmpty
        return [Line(text: spoken
            ? "список поиска объявляет \(value.split(separator: ",").count) целей"
            : "список поиска не объявляет цели", ok: spoken)]
    }

    /// Пользовательские действия нужны, чтобы играть без зрения.
    private static func customActionLines(in root: UIView) -> [Line] {
        guard let notice = find(root, identifier: "notice") else {
            return [Line(text: "нет подсказки на поле", ok: false)]
        }
        let names = (notice.accessibilityCustomActions ?? []).map(\.name)
        let expected = ["Выбрать следующую область", "Искать в выбранной области",
                        "Атаковать ближайшего безопасного врага"]
        let missing = expected.filter { !names.contains($0) }
        return [Line(text: missing.isEmpty
            ? "пользовательские действия на месте: \(names.count)"
            : "нет действий: \(missing.joined(separator: ", "))", ok: missing.isEmpty)]
    }

    /// Читаемый текст кнопки: и старый заголовок, и заголовок в конфигурации.
    private static func title(of view: UIView) -> String? {
        guard let button = view as? UIButton else { return nil }
        return button.title(for: .normal) ?? button.configuration?.title
    }

    /// Собирает интерактивные элементы: кнопки и элементы с признаком «кнопка».
    private static func collect(in view: UIView, into result: inout [UIView]) {
        if view is UIControl || (view.isAccessibilityElement && view.accessibilityTraits.contains(.button)) {
            result.append(view)
        }
        for subview in view.subviews { collect(in: subview, into: &result) }
    }

    /// Ищет элемент по идентификатору доступности.
    private static func find(_ view: UIView, identifier: String) -> UIView? {
        if view.accessibilityIdentifier == identifier { return view }
        for subview in view.subviews {
            if let found = find(subview, identifier: identifier) { return found }
        }
        return nil
    }
}
