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
                expectWholeLines()
                keep("\(name) \(size)")
                let upright = page.label
                XCUIDevice.shared.orientation = .landscapeLeft
                expectation(for: NSPredicate(format: "label != %@", upright), evaluatedWith: page)
                waitForExpectations(timeout: 30)
                expectWholeLines()
                keep("\(name) \(size) wide")
                close()
            }
        }
    }

    private func expectWholeLines() {
        let whole = expectation(for: NSPredicate(format: "value BEGINSWITH '0 of '"), evaluatedWith: page)
        let result = XCTWaiter.wait(for: [whole], timeout: 30)
        XCTAssertEqual(result, .completed, "\(page.value ?? "no page")")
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
        expectation(for: NSPredicate(format: "label != %@", place), evaluatedWith: page)
        waitForExpectations(timeout: 30)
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

    func testALongBook() {
        app.launch()
        open("긴 책")
        let start = Date.now
        wait(for: "1 / ", timeout: 90)
        print("A long book: \(page.label) in \(Date.now.timeIntervalSince(start)) s")
        tap(0.5)
        app.buttons["목차"].tap()
        app.buttons["5장. 강가의 아침"].tap()
        expectation(for: NSPredicate(format: "NOT label BEGINSWITH '1 / '"), evaluatedWith: page)
        waitForExpectations(timeout: 30)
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
