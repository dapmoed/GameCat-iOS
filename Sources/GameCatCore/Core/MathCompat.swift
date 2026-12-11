/**
 Математика, совпадающая с JavaScript.

 Веб-ядро считает на числах IEEE 754, и некоторые функции в V8 считаются
 иначе, чем в системной библиотеке: результат отличается на единицу в
 последнем бите. Для правил это неважно, но партии должны повторяться до
 последнего шага, поэтому такие места считаются так же, как в V8.
 */

/// Гипотенуза как `Math.hypot` в V8.
///
/// V8 не считает корень из суммы квадратов напрямую: он делит меньшее число
/// на большее и умножает результат. Формула даёт то же число, что и V8, до
/// последнего бита; наивный `sqrt(x * x + y * y)` расходится примерно в трети
/// случаев.
public func jsHypot(_ x: Double, _ y: Double) -> Double {
    if x.isInfinite || y.isInfinite { return .infinity }
    if x.isNaN || y.isNaN { return .nan }
    let ax = abs(x)
    let ay = abs(y)
    let a = Swift.max(ax, ay)
    let b = Swift.min(ax, ay)
    if a == 0 { return 0 }
    if b == 0 { return a }
    let ratio = b / a
    return a * (1 + ratio * ratio).squareRoot()
}

/// Округление как `Math.round`: половина rounds вверх.
public func jsRound(_ value: Double) -> Double {
    (value + 0.5).rounded(.down)
}

/// `Math.round` с возвратом целого числа.
public func jsRoundToInt(_ value: Double) -> Int {
    Int(jsRound(value))
}
