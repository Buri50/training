import XCTest

/// Geht durch die App wie ein Mensch und macht dabei Bilder.
final class AblaufTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += ["-testdaten"]
        app.launch()
    }

    private func bild(_ name: String) {
        let b = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        b.name = name
        b.lifetime = .keepAlways
        add(b)
    }

    func testWatchVerbinden() {
        XCTAssertTrue(app.webViews.buttons["Watch"].waitForExistence(timeout: 90))
        bild("1-Woche")
        app.webViews.buttons["Watch"].tap()
        // Beim Wiederholen ist die App schon verbunden, dann stehen die Werte gleich da
        let verbinden = app.webViews.buttons["Mit Apple Health verbinden"]
        if verbinden.waitForExistence(timeout: 20) {
            bild("2-Watch-leer")
            verbinden.tap()
            // Einmal zum Anlegen der Testwerte, einmal zum Lesen
            for runde in 1...2 { erlaubnis(runde) }
        }
        // Jede Kachel ist ein Knopf, die Werte stehen in seinem Namen
        let schritte = app.webViews.buttons.matching(NSPredicate(format: "label CONTAINS 'Schritte'")).firstMatch
        let da = schritte.waitForExistence(timeout: 90)
        if !da { print("SICHTBAR", app.webViews.buttons.allElementsBoundByIndex.prefix(20).map(\.label), app.webViews.staticTexts.allElementsBoundByIndex.prefix(20).map(\.label)) }
        XCTAssertTrue(da)
        XCTAssertTrue(schritte.label.contains("4.321") || schritte.label.contains("4321") || schritte.label.contains("4,321"), schritte.label)
        bild("4-Watch-Daten")
    }

    private func erlaubnis(_ runde: Int) {
        let alle = app.tables.cells.matching(NSPredicate(format: "label CONTAINS[c] 'alle' AND (label CONTAINS[c] 'aktivieren' OR label CONTAINS[c] 'einschalten')")).firstMatch
        let alleText = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH[c] 'Alle ' OR label BEGINSWITH[c] 'Turn On All'")).firstMatch
        if alle.waitForExistence(timeout: 20) { alle.tap() } else if alleText.waitForExistence(timeout: 10) { alleText.tap() }
        bild("3-Erlaubnis-\(runde)")
        let ok = app.buttons.matching(NSPredicate(format: "label IN {'Erlauben', 'Allow'}")).firstMatch
        if ok.waitForExistence(timeout: 10) { ok.tap() }
        sleep(3)
    }
}
