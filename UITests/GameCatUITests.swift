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
        let bottom: CGFloat = size.height > 800 ? 34 : 0
        let available = size.height - top - bottom - 100
        let scale = min(size.width / 540, available / 856)
        let dx = (size.width - 540 * scale) / 2
        let dy = size.height - bottom - max(0, (available - 960 * scale) / 2) - 960 * scale
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let points = [(16,172),(240,420),(33,205),(36,238),(18,268),(26,302),(34,336),
                      (18,368),(30,398),(22,432),(16,462),(211,330),(211,362),(238,378),(200,398)]
        let ready = NSPredicate(format: "value CONTAINS %@", "Найди")
        let wait = XCTNSPredicateExpectation(predicate: ready, object: app.staticTexts["notice"])
        XCTAssertEqual(XCTWaiter.wait(for: [wait], timeout: 12), .completed)
        for (index, point) in points.enumerated() {
            let x = dx + CGFloat(point.0 * 2) * scale
            let y = dy + CGFloat(point.1 * 2) * scale
            print("FIELD \(index + 1) screen=\(x),\(y) logical=\(point.0 * 2),\(point.1 * 2)")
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
