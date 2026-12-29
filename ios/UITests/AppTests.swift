import XCTest

/// Opens the app with the books of ios/samples.cjs, which must be in ios/build/samples.
class AppTests: XCTestCase {
    let app = XCUIApplication()
    var page: XCUIElement { app.staticTexts["page"] }
    let folder = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

    /// The tests know the buttons by their Korean names.
    let korean = ["-AppleLanguages", "(ko)"]

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = korean + ["-samples", folder.appending(path: "build/samples").path]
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

    /// How light the screen is at a point, both from 0 to 1.
    func light(_ x: Double, _ y: Double) -> Double {
        let picture = XCUIScreen.main.screenshot().image.cgImage!
        var point: [UInt8] = [0]
        let (width, height) = (Double(picture.width), Double(picture.height))
        let context = CGContext(
            data: &point, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 1,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        context.draw(picture, in: CGRect(x: -x * width, y: (y - 1) * height, width: width, height: height))
        return Double(point[0]) / 255
    }

    func keep(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }
}
