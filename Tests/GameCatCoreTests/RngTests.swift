/**
 Генератор случайных чисел: партия должна повторяться по зерну.

 Порт `tests/core/rng.test.ts`.
 */
import XCTest
@testable import GameCatCore

final class RngTests: XCTestCase {
    /// Одно зерно — одна и та же последовательность.
    func test_одно_зерно_одна_и_та_же_последовательность() {
        let a = Rng(seed: 42)
        let b = Rng(seed: 42)
        let first = (0..<20).map { _ in a.next() }
        let second = (0..<20).map { _ in b.next() }
        XCTAssertEqual(first, second)
    }

    /// Разные зёрна дают разные последовательности.
    func test_разные_зёрна_дают_разные_последовательности() {
        let a = Rng(seed: 1)
        let b = Rng(seed: 2)
        let first = (0..<20).map { _ in a.next() }
        let second = (0..<20).map { _ in b.next() }
        XCTAssertNotEqual(first, second)
    }

    /// Числа лежат в [0, 1).
    func test_числа_лежат_в_нуле_и_единице() {
        let rng = Rng(seed: 7)
        for _ in 0..<500 {
            let value = rng.next()
            XCTAssertGreaterThanOrEqual(value, 0)
            XCTAssertLessThan(value, 1)
        }
    }

    /// Целые числа лежат в заданном диапазоне включительно.
    func test_целые_числа_лежат_в_заданном_диапазоне() {
        let rng = Rng(seed: 11)
        for _ in 0..<500 {
            let value = rng.int(1, 6)
            // В оригинале проверялось ещё и целочисленность: в порте это тип Int.
            XCTAssertGreaterThanOrEqual(value, 1)
            XCTAssertLessThanOrEqual(value, 6)
        }
    }

    /// Числа из диапазона лежат в нём.
    func test_числа_из_диапазона_лежат_в_нём() {
        let rng = Rng(seed: 3)
        for _ in 0..<200 {
            let value = rng.range(-5, 5)
            XCTAssertGreaterThanOrEqual(value, -5)
            XCTAssertLessThan(value, 5)
        }
    }

    /// `pick` берёт элемент массива.
    func test_pick_берёт_элемент_массива() {
        let rng = Rng(seed: 5)
        let items = ["а", "б", "в"]
        for _ in 0..<50 {
            XCTAssertTrue(items.contains(rng.pick(items)))
        }
    }

    /// `chance`: p = 0 — никогда, p = 1 — всегда.
    func test_chance_на_краях_диапазона() {
        let rng = Rng(seed: 9)
        for _ in 0..<100 {
            XCTAssertFalse(rng.chance(0))
            XCTAssertTrue(rng.chance(1))
        }
    }

    /// `chance(0.5)` срабатывает примерно в половине случаев.
    func test_chance_половины_срабатывает_примерно_в_половине_случаев() {
        let rng = Rng(seed: 13)
        var hits = 0
        for _ in 0..<2000 {
            if rng.chance(0.5) { hits += 1 }
        }
        XCTAssertGreaterThan(hits, 800)
        XCTAssertLessThan(hits, 1200)
    }

    /// Состояние можно сохранить и вернуть.
    func test_состояние_можно_сохранить_и_вернуть() {
        let rng = Rng(seed: 21)
        for _ in 0..<5 { rng.next() }
        let saved = rng.state
        let expected = rng.next()
        rng.setState(saved)
        XCTAssertEqual(rng.next(), expected)
    }
}
