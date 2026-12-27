import XCTest

/// Opens the app with the books of ios/samples.cjs, which must be in ios/build/samples.
class AppTests: XCTestCase {
    let app = XCUIApplication()
    var page: XCUIElement { app.staticTexts["page"] }
    let folder = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = ["-samples", folder.appending(path: "build/samples").path]
    }

    func open(_ name: String) {
        let book = app.buttons[name]
        XCTAssertTrue(book.waitForExistence(timeout: 30))
        book.tap()
    }

    func wait(for start: String, timeout: Double = 60) {
        if page(becomes: NSPredicate(format: "label BEGINSWITH %@", start), timeout: timeout) { return }
        // Where it stopped, if the book is still being opened.
        let loading = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'loading'")).firstMatch
        XCTFail("No page \(start): \(page.exists ? page.label : loading.exists ? loading.identifier : "nothing")")
    }

    func page(becomes predicate: NSPredicate, timeout: Double = 30) -> Bool {
        let there = XCTNSPredicateExpectation(predicate: predicate, object: page)
        return XCTWaiter.wait(for: [there], timeout: timeout) == .completed
    }

    func tap(_ x: Double) {
        app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5)).tap()
    }

    /// Brings the controls and presses one of them.
    func press(_ control: String) {
        tap(0.5)
        let button = app.buttons[control]
        XCTAssertTrue(button.waitForExistence(timeout: 30), "no \(control): \(page.value ?? "no page")")
        button.tap()
    }

    func keep(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }
}
