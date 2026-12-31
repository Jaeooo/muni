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

    /// WebKit cuts grids and leaves headings alone; the page has to stop both. The answer also tells
    /// what WebKit does without that, or the book would prove nothing.
    func testNothingIsCutAtTheEndOfAPage() throws {
        let check = try String(contentsOf: folder.appending(path: "cut-lines.js"), encoding: .utf8)
        app.launchEnvironment["CHECK"] = """
            const check = () => { \(check) }
            const now = check()
            const bare = document.createElement('style')
            bare.textContent = ':root #book .whole, :root #book .held { break-inside: auto !important } :root #book .held::after { display: none }'
            document.head.append(bare)
            const before = check()
            bare.remove()
            return now + ' | without: ' + before
            """
        let first = app.launchArguments
        for size in ["14", "18", "30"] {
            app.launchArguments = first + ["-size", size]
            app.launch()
            open("셈이 있는 책")
            wait(for: "1 / ")
            _ = page(becomes: NSPredicate(format: "value CONTAINS 'without'"))
            let seen = page.value as? String ?? "no answer"
            print("At the end of a page, \(size): \(page.label) \(seen)")
            for _ in 1...4 { tap(0.9) }
            sleep(1)
            keep("calculations \(size)")
            let parts = seen.components(separatedBy: " | without: ")
            XCTAssertTrue(parts[0].hasPrefix("0 of ") && parts[0].hasSuffix(" 0 alone"), seen)
            XCTAssertFalse(parts.last!.hasPrefix("0 of "), "nothing to cut: \(seen)")
        }
    }

    private func expectWholeLines() {
        let whole = page(becomes: NSPredicate(format: "value BEGINSWITH '0 of '"))
        XCTAssertTrue(whole, "\(page.value ?? "no page")")
    }

    /// A cover has no letters to find it by.
    func testTheCoverStays() {
        app.launch()
        open("강가의 아침")
        wait(for: "1 / ")
        sleep(2)
        let cover = page.label
        XCTAssertTrue(cover.hasPrefix("1 / "), cover)
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(page(becomes: NSPredicate(format: "label != %@ AND label BEGINSWITH '1 / '", cover)), page.label)
        XCUIDevice.shared.orientation = .portrait
        wait(for: cover)
    }

    func testTheSamePlaceAfterTurningThePhone() {
        app.launch()
        open("강가의 아침")
        wait(for: "1 / ")
        for number in 2...5 {
            tap(0.9)
            wait(for: "\(number) / ")
        }
        // At once, while the page may still be turning.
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
        app.launchArguments = korean
        app.launch()
        XCTAssertTrue(app.buttons["강가의 아침"].waitForExistence(timeout: 30))
        keep("shelf with a cover")
        open("강가의 아침")
        wait(for: place)
    }

    func testTheIconOnTheHomeScreen() {
        app.launch()
        XCUIDevice.shared.press(.home)
        sleep(2)
        keep("home light")
        // The home screen has its own setting for dark icons.
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).press(forDuration: 2)
        for step in ["Edit", "Customize", "Dark"] {
            let button = home.buttons[step].firstMatch
            guard button.waitForExistence(timeout: 10) else {
                print("Icons: no \(step) in \(home.buttons.allElementsBoundByIndex.map(\.label))")
                break
            }
            button.tap()
            sleep(2)
        }
        keep("home settings")
        XCUIDevice.shared.press(.home)
        sleep(2)
        keep("home dark")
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
        app.launchArguments = korean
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
