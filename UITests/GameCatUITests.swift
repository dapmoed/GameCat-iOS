import XCTest

@MainActor
final class GameCatUITests: XCTestCase {
    func testKitchenTouchesAndShop() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-scenario", "touches", "-seed", "1"]
        app.launch()
        func press(_ id: String) {
            let b = app.buttons[id]
            XCTAssertTrue(b.waitForExistence(timeout: 12), id)
            XCTAssertGreaterThanOrEqual(b.frame.height, 44)
            XCTAssertTrue(b.isHittable, id)
            b.tap()
        }
        // Такой элемент доступен только в отдельной тестовой установке.
        XCTAssertTrue(app.buttons["qa.play"].waitForExistence(timeout: 12))
        press("qa.play")
        let pause = app.buttons["pause"]
        XCTAssertTrue(pause.waitForExistence(timeout: 12))
        let size = app.frame.size
        let top = pause.frame.minY - 4
        let list = app.descendants(matching: .any)["searchList"]
        XCTAssertTrue(list.waitForExistence(timeout: 12))
        let scale = min(size.width / 540, (list.frame.minY - top - 100) / 768)
        let dx = (size.width - 540 * scale) / 2
        let dy = list.frame.minY - 960 * scale
        let origin = app.coordinate(withNormalizedOffset: .zero)
        // Эталонные точки иллюстрации для seed 1. Не берём ответы из hit.bin.
        let points = [(146,420),(249,268),(351,581),(417,586),(386,896),
                      (209,277),(295,418),(42,734),(466,217),(44,642),
                      (471,674),(365,500),(364,372),(133,810),(505,211)]
        let ready = NSPredicate(format: "value CONTAINS %@", "Найди")
        let wait = XCTNSPredicateExpectation(predicate: ready, object: app.staticTexts["notice"])
        XCTAssertEqual(XCTWaiter.wait(for: [wait], timeout: 12), .completed)
        list.tap()
        press("continue")
        // Фонарь есть на месте, но не входит в список данной партии.
        origin.withOffset(CGVector(dx: dx + 166 * scale, dy: dy + 408 * scale)).tap()
        XCTAssertTrue(app.staticTexts["progress"].label.contains(" 0/15"))
        for (index, point) in points.enumerated() {
            let x = dx + CGFloat(point.0) * scale
            let y = dy + CGFloat(point.1) * scale
            print("FIELD \(index + 1) screen=\(x),\(y) logical=\(point.0),\(point.1)")
            origin.withOffset(CGVector(dx: x, dy: y)).tap()
            if index < 14 {
                let progress = app.staticTexts["progress"]
                let hit = NSPredicate(format: "label CONTAINS %@", " \(index + 1)/15")
                let expect = XCTNSPredicateExpectation(predicate: hit, object: progress)
                XCTAssertEqual(XCTWaiter.wait(for: [expect], timeout: 12), .completed, progress.label)
            }
        }
        let card = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'card.'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
        press("pause")
        press("leave")
        press("confirm")
        press("profile")
        press("buy.health")
        XCTAssertTrue(app.staticTexts["Медали · 0"].waitForExistence(timeout: 5))
    }
}

extension GameCatUITests {
    func testLargeTextAndQuietEffects() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-scenario", "touches", "-seed", "1",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        app.launch()
        let play = app.buttons["qa.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 20))
        let title = app.staticTexts["GameCat"]
        XCTAssertGreaterThan(title.frame.height, 60, "Нужна фактическая проверка увеличенного текста")
        let options = app.buttons["options"]
        if !options.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(options.isHittable)
        options.tap()
        let effects = app.buttons["effects"]
        XCTAssertTrue(effects.waitForExistence(timeout: 8))
        if !effects.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(effects.isHittable)
        XCTAssertEqual(effects.label, "Обычные эффекты")
        effects.tap()
        XCTAssertEqual(effects.label, "Эффекты снижены")
    }
}
