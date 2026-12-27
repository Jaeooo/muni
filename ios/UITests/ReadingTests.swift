import XCTest

/// Reads the books of ios/samples.cjs, which must be in ios/build/samples.
final class ReadingTests: XCTestCase {
    private let app = XCUIApplication()
    private var page: XCUIElement { app.staticTexts["page"] }

    override func setUp() {
        continueAfterFailure = false
        let samples = URL(filePath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "build/samples")
        app.launchArguments = ["-samples", samples.path]
    }

    func testABookIsReadAndOpensWhereItWas() {
        app.launch()
        keep("shelf")
        open("강가의 아침")
        wait(for: "1 / ")
        tap(0.9)
        wait(for: "2 / ")
        keep("epub")
        app.swipeLeft()
        wait(for: "3 / ")
        // Nothing but a tap in the middle brings the controls.
        app.swipeUp()
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        XCTAssertFalse(app.buttons["목차"].waitForExistence(timeout: 1))
        tap(0.1)
        wait(for: "2 / ")

        tap(0.5)
        app.buttons["목차"].tap()
        keep("contents")
        app.buttons["3장. 강가의 아침"].tap()
        expectation(for: NSPredicate(format: "NOT label BEGINSWITH '2 / '"), evaluatedWith: page)
        waitForExpectations(timeout: 10)
        let place = page.label

        tap(0.5)
        app.buttons["보기"].tap()
        app.buttons["명조"].tap()
        app.buttons["종이"].tap()
        keep("style")
        app.buttons["고딕"].tap()
        // Beside the sheet, which closes it.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
        app.buttons["닫기"].tap()
        open("강가의 아침")
        wait(for: place)
    }

    func testOtherKinds() {
        app.launchArguments += ["-theme", "dark"]
        app.launch()
        for name in ["읽기 좋은 문서", "짧은 메모", "워드 문서", "알파"] {
            open(name)
            wait(for: "1 / ")
            keep(name)
            tap(0.9)
            wait(for: "2 / ")
            tap(0.5)
            app.buttons["닫기"].tap()
        }
    }

    private func open(_ name: String) {
        let book = app.buttons[name]
        XCTAssertTrue(book.waitForExistence(timeout: 20))
        book.tap()
    }

    private func wait(for start: String) {
        expectation(for: NSPredicate(format: "label BEGINSWITH %@", start), evaluatedWith: page)
        waitForExpectations(timeout: 20)
    }

    private func tap(_ x: Double) {
        app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5)).tap()
    }

    private func keep(_ name: String) {
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }
}
