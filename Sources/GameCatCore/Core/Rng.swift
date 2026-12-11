/**
 Генератор случайных чисел с зерном. Раздел дизайна 9: партия должна
 повторяться, иначе её не расследовать, поэтому в ядре нет `Math.random`.

 Алгоритм — mulberry32: одно 32-битное число состояния, от него считается
 следующее. Зерно задаётся один раз, состояние можно сохранить и вернуть.
 */

/// Состояние генератора: одно 32-битное число.
public typealias RngState = UInt32

/// Общий интерфейс генератора: и обычный, и привязанный к партии.
public protocol RandomSource: AnyObject {
    /// Следующее число в диапазоне [0, 1).
    @discardableResult
    func next() -> Double
    /// Число в диапазоне [min, max).
    func range(_ min: Double, _ max: Double) -> Double
    /// Целое число в диапазоне [min, max] включительно.
    func int(_ min: Int, _ max: Int) -> Int
    /// Случайный элемент массива.
    func pick<T>(_ items: [T]) -> T
    /// Вероятность p: true с вероятностью p.
    func chance(_ p: Double) -> Bool
    /// Текущее состояние генератора — его можно сохранить.
    var state: RngState { get }
    /// Восстановить состояние генератора.
    func setState(_ next: RngState)
}

/// Генератор случайных чисел.
public final class Rng: RandomSource {
    private var s: UInt32

    /// Создаёт генератор по зерну. Одинаковое зерно — одинаковая последовательность.
    public init(seed: UInt32) {
        s = seed
    }

    /// Следующее число в диапазоне [0, 1).
    @discardableResult
    public func next() -> Double {
        s = s &+ 0x6d2b79f5
        var t = s
        t = (t ^ (t >> 15)) &* (t | 1)
        t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
        return Double(t ^ (t >> 14)) / 4294967296.0
    }

    /// Число в диапазоне [min, max).
    public func range(_ min: Double, _ max: Double) -> Double {
        min + next() * (max - min)
    }

    /// Целое число в диапазоне [min, max] включительно.
    public func int(_ min: Int, _ max: Int) -> Int {
        if max < min { return min }
        return min + Int((next() * Double(max - min + 1)).rounded(.down))
    }

    /// Случайный элемент массива.
    public func pick<T>(_ items: [T]) -> T {
        items[int(0, items.count - 1)]
    }

    /// Вероятность p: true с вероятностью p.
    public func chance(_ p: Double) -> Bool {
        if p <= 0 { return false }
        if p >= 1 { return true }
        return next() < p
    }

    /// Текущее состояние генератора — его можно сохранить.
    public var state: UInt32 { s }

    /// Восстановить состояние генератора.
    public func setState(_ next: RngState) {
        s = next
    }
}

/**
 Генератор, состояние которого лежит в самой партии: после каждого числа
 состояние записывается обратно, поэтому партия повторяется по зерну.
 */
public final class BoundRng: RandomSource {
    private let rng: Rng
    private let write: (RngState) -> Void

    /// Создаёт генератор поверх партии.
    public init(read: @escaping () -> RngState, write: @escaping (RngState) -> Void) {
        rng = Rng(seed: read())
        self.write = write
    }

    /// Следующее число в диапазоне [0, 1).
    @discardableResult
    public func next() -> Double {
        let value = rng.next()
        save()
        return value
    }

    /// Число в диапазоне [min, max).
    public func range(_ min: Double, _ max: Double) -> Double {
        let value = rng.range(min, max)
        save()
        return value
    }

    /// Целое число в диапазоне [min, max] включительно.
    public func int(_ min: Int, _ max: Int) -> Int {
        let value = rng.int(min, max)
        save()
        return value
    }

    /// Случайный элемент массива.
    public func pick<T>(_ items: [T]) -> T {
        let value = rng.pick(items)
        save()
        return value
    }

    /// Вероятность p: true с вероятностью p.
    public func chance(_ p: Double) -> Bool {
        let value = rng.chance(p)
        save()
        return value
    }

    /// Текущее состояние генератора.
    public var state: RngState { rng.state }

    /// Восстановить состояние генератора.
    public func setState(_ next: RngState) {
        rng.setState(next)
        save()
    }

    private func save() {
        write(rng.state)
    }
}
