import XCTest

final class EdgeTests: AppTests {
    /// With the smallest and the largest letters, upright and on its side.
    func testNoLineIsCut() throws {
        app.launchEnvironment["CHECK"] = try String(
            contentsOf: folder.appending(path: "cut-lines.js"), encoding: .utf8)
        let first = app.launchArguments
        for size in ["14", "30"] {
            app.launchArguments = first + ["-size", size]
            app.launch()
            for name in ["강가의 아침", "읽기 좋은 문서"] {
                XCUIDevice.shared.orientation = .portrait
                open(name)
                wait(for: "1 / ")
                keep("\(name) \(size)")
                expectWholeLines()
                let upright = page.label
                XCUIDevice.shared.orientation = .landscapeLeft
                XCTAssertTrue(page(becomes: NSPredicate(format: "label != %@", upright)))
                expectWholeLines()
                keep("\(name) \(size) wide")
                press("닫기")
            }
        }
    }

    private func expectWholeLines() {
        let whole = page(becomes: NSPredicate(format: "value BEGINSWITH '0 of '"))
        XCTAssertTrue(whole, "\(page.value ?? "no page")")
    }

    func testTheSamePlaceAfterTurningThePhone() {
        app.launch()
        open("강가의 아침")
        wait(for: "1 / ")
        for number in 2...5 {
            tap(0.9)
            wait(for: "\(number) / ")
        }
        // The page tells its place once it has settled.
        sleep(1)
        let place = page.label
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(page(becomes: NSPredicate(format: "label != %@", place)))
        XCUIDevice.shared.orientation = .portrait
        wait(for: place)
    }

    func testTheSamePlaceAfterTheAppWasClosed() {
        app.launch()
        open("강가의 아침")
        wait(for: "1 / ")
        tap(0.9)
        tap(0.9)
        wait(for: "3 / ")
        sleep(1)
        let place = page.label
        app.terminate()
        // Without the samples, which would start afresh.
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.buttons["강가의 아침"].waitForExistence(timeout: 30))
        keep("shelf with a cover")
        open("강가의 아침")
        wait(for: place)
    }

    func testAnotherIcon() {
        app.launch()
        let picker = app.buttons["앱 아이콘"]
        XCTAssertTrue(picker.waitForExistence(timeout: 30))
        picker.tap()
        for name in ["노을", "바다", "무늬", "무채색"] {
            let icon = app.buttons[name]
            XCTAssertTrue(icon.waitForExistence(timeout: 30))
            keep("icons before \(name)")
            icon.tap()
            // iOS tells about the change. Its button is named in the language of the phone.
            let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            let alert = [app, springboard].map { $0.alerts.buttons.firstMatch }
            let shown = XCTNSPredicateExpectation(
                predicate: NSPredicate { _, _ in alert.contains { $0.exists } }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [shown], timeout: 30), .completed, "no word about \(name)")
            alert.first { $0.exists }?.tap()
            let chosen = XCTNSPredicateExpectation(predicate: NSPredicate(format: "selected == true"), object: icon)
            XCTAssertEqual(XCTWaiter.wait(for: [chosen], timeout: 30), .completed, "\(name) not chosen")
            XCUIDevice.shared.press(.home)
            sleep(2)
            keep("home \(name)")
            app.activate()
        }
    }

    func testAPDFOpensAtItsLastPage() {
        app.launch()
        open("알파")
        wait(for: "1 / 5")
        tap(0.9)
        wait(for: "2 / 5")
        tap(0.9)
        wait(for: "3 / 5")
        app.terminate()
        app.launchArguments = []
        app.launch()
        open("알파")
        wait(for: "3 / 5")
    }

    func testFilesThatCannotBeRead() {
        app.launch()
        for name in ["깨진 책", "깨진 문서"] {
            open(name)
            XCTAssertTrue(app.staticTexts["파일을 열지 못했어요"].waitForExistence(timeout: 30))
            keep(name)
            app.buttons["닫기"].tap()
        }
    }

    func testAFileIsRemoved() {
        app.launch()
        let book = app.buttons["짧은 메모"]
        XCTAssertTrue(book.waitForExistence(timeout: 30))
        book.press(forDuration: 1.5)
        app.buttons["지우기"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["이 파일을 지울까요?"].waitForExistence(timeout: 10))
        keep("remove")
        app.buttons["지우기"].firstMatch.tap()
        XCTAssertTrue(book.waitForNonExistence(timeout: 10))
    }
}
