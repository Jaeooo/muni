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

    func wait(for start: String, timeout: Double = 30) {
        let there = expectation(for: NSPredicate(format: "label BEGINSWITH %@", start), evaluatedWith: page)
        let result = XCTWaiter.wait(for: [there], timeout: timeout)
        if result == .completed { return }
        // Where it stopped, if the book is still being opened.
        let loading = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'loading'")).firstMatch
        XCTFail("No page \(start): \(page.exists ? page.label : loading.exists ? loading.identifier : "nothing")")
    }

    func tap(_ x: Double) {
        app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5)).tap()
    }

    func close() {
        tap(0.5)
        app.buttons["닫기"].tap()
    }

    func keep(_ name: String) {
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }
}
