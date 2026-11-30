import XCTest

final class PressJourney: XCTestCase {
    let app = XCUIApplication()
    func launch(_ lang: String = "en-GB") {
        app.launchArguments = ["-AppleLanguages", "(\(lang))", "-AppleLocale", lang.replacingOccurrences(of: "-", with: "_")]
        app.launch()
    }
    func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = name; shot.lifetime = .keepAlways; add(shot)
    }
    func testEditSaveReopenAndExport() {
        continueAfterFailure = false; launch()
        XCTAssertTrue(app.buttons["drawer"].waitForExistence(timeout: 8))
        capture("01-print-bench")
        app.buttons["block1"].tap()
        app.buttons["undo"].tap()
        XCTAssertTrue(app.buttons["rename"].label.contains("Sentinel"))
        app.buttons["Redo"].tap()
        XCTAssertTrue(app.buttons["rename"].label.contains("Leap"))
        app.buttons["carve"].tap()
        let sheet = app.descendants(matching: .any)["printingSurface"].firstMatch
        let from = sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.38,dy: 0.38))
        from.press(forDuration: 0.12, thenDragTo: sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.67,dy: 0.62)))
        app.buttons["carve"].tap()
        app.buttons["drawer"].tap(); app.buttons["duplicate"].tap()
        XCTAssertTrue(app.buttons["rename"].label.contains("Leap II"))
        app.terminate(); launch()
        XCTAssertTrue(app.buttons["rename"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["rename"].label.contains("Leap II"))
        app.buttons["drawer"].tap(); capture("02-print-drawer"); app.buttons["Done"].tap()
        app.buttons["export"].tap()
        XCTAssertTrue(app.buttons["Save"].firstMatch.waitForExistence(timeout: 10))
        app.buttons["Save"].firstMatch.tap()
        let replace = app.buttons["Replace"].firstMatch
        if replace.waitForExistence(timeout: 1) { replace.tap() }
        XCTAssertTrue(app.buttons["drawer"].waitForExistence(timeout: 8))
    }
    func testStartFromAnEdition() {
        launch()
        let preset = app.buttons["preset0"]
        for _ in 0..<4 where !preset.isHittable { app.swipeUp() }
        XCTAssertTrue(preset.isHittable)
        preset.tap()
        XCTAssertTrue(app.buttons["rename"].label.contains("Bamboo"))
        XCTAssertTrue(app.buttons["drawer"].isHittable)
        app.terminate(); launch()
        XCTAssertTrue(app.buttons["rename"].label.contains("Bamboo"))
    }
    func testTranslatedTools() {
        launch("ar"); XCTAssertTrue(app.buttons["drawer"].waitForExistence(timeout: 8))
        XCTAssertEqual(app.buttons["drawer"].label, "درج المطبوعات"); capture("03-arabic")
        app.terminate(); launch("zh-Hant")
        XCTAssertEqual(app.buttons["drawer"].label, "版畫收藏")
        app.terminate(); launch("pt-BR")
        XCTAssertEqual(app.buttons["drawer"].label, "Gaveta de gravuras")
    }
}
