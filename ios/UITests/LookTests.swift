import XCTest

/// The controls and how each screen looks.
final class LookTests: AppTests {
    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
    }

    func testTheSliderGoesToAPage() {
        app.launch()
        for name in ["강가의 아침", "알파"] {
            open(name)
            wait(for: "1 / ")
            // Once the fonts are there, too.
            sleep(2)
            let pages = Int(page.label.components(separatedBy: " / ")[1])!
            tap(0.5)
            let slider = app.sliders.firstMatch
            XCTAssertTrue(slider.waitForExistence(timeout: 30))
            // Past its end: `adjust` stops a little before.
            slider.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: 0.5)).press(
                forDuration: 0.2,
                thenDragTo: slider.coordinate(withNormalizedOffset: CGVector(dx: 1.15, dy: 0.5)))
            wait(for: "\(pages) / \(pages)")
            // It stays there, and the next page back is the one before.
            sleep(3)
            XCTAssertTrue(page.label.hasPrefix("\(pages) / "), page.label)
            keep("slider \(name)")
            tap(0.1)
            wait(for: "\(pages - 1) / ")
            press("닫기")
        }
    }

    func testThemes() {
        app.launch()
        open("강가의 아침")
        wait(for: "1 / ")
        tap(0.9)
        wait(for: "2 / ")
        press("보기")
        for (name, lightness) in [("어둡게", 0.0...0.2), ("종이", 0.6...0.97), ("밝게", 0.6...1), ("어둡게", 0.0...0.2), ("자동", 0.6...1)] {
            app.buttons[name].tap()
            sleep(2)
            let ground = light(0.5, 0.97)
            XCTAssertTrue(lightness.contains(ground), "\(name): \(ground)")
            keep("sheet \(name)")
        }
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
        // The controls are still there.
        let contents = app.buttons["목차"]
        XCTAssertTrue(contents.waitForExistence(timeout: 30))
        sleep(1)
        contents.tap()
        sleep(2)
        keep("sheet contents")
    }

    func testControlsInEachTheme() {
        for theme in ["sepia", "dark"] {
            app.launchArguments = korean + ["-samples", folder.appending(path: "build/samples").path, "-theme", theme]
            app.launch()
            open("강가의 아침")
            wait(for: "1 / ")
            tap(0.9)
            wait(for: "2 / ")
            tap(0.5)
            XCTAssertTrue(app.sliders.firstMatch.waitForExistence(timeout: 30))
            sleep(1)
            keep("controls \(theme)")
        }
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(3)
        keep("controls wide")
        app.buttons["보기"].tap()
        sleep(1)
        keep("sheet wide")
        app.buttons["밝게"].tap()
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)).tap()
        app.buttons["목차"].tap()
        sleep(1)
        keep("sheet contents wide")
        app.buttons["2장. 강가의 아침"].tap()
        sleep(1)
        keep("reading wide")
        press("닫기")
        XCTAssertTrue(app.buttons["강가의 아침"].waitForExistence(timeout: 30))
        sleep(1)
        keep("shelf wide")
    }

    /// The panel goes with a pull at its heading and stays with a small one.
    func testThePanelIsPulledDown() {
        app.launch()
        open("강가의 아침")
        wait(for: "1 / ")
        press("목차")
        let heading = app.staticTexts["강가의 아침"]
        XCTAssertTrue(heading.waitForExistence(timeout: 30))
        let start = heading.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: 250)))
        XCTAssertTrue(heading.waitForNonExistence(timeout: 10))
        // The size is set when the slider is let go.
        let before = page.label
        app.buttons["보기"].tap()
        let slider = app.sliders["글자 크기"]
        XCTAssertTrue(slider.waitForExistence(timeout: 30))
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).press(
            forDuration: 0.1, thenDragTo: slider.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
        keep("sheet large letters")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
        XCTAssertTrue(page(becomes: NSPredicate(format: "label != %@", before)))
    }

    func testAnEmptyShelf() {
        app.launchArguments = korean + ["-samples", "/no such folder"]
        app.launch()
        XCTAssertTrue(app.buttons["서재가 비어 있어요"].waitForExistence(timeout: 30))
        keep("shelf empty")
    }
}

/// On a phone that .github/workflows/ios.yml made dark: XCUIDevice.appearance did nothing there.
final class DarkTests: AppTests {
    func testADarkPhone() {
        app.launch()
        XCTAssertTrue(app.buttons["강가의 아침"].waitForExistence(timeout: 30))
        sleep(2)
        keep("shelf dark")
        XCTAssertLessThan(light(0.02, 0.6), 0.3)
        open("강가의 아침")
        wait(for: "1 / ")
        press("보기")
        for (name, lightness) in [("자동", 0.0...0.2), ("밝게", 0.6...1), ("자동", 0.0...0.2)] {
            app.buttons[name].tap()
            sleep(2)
            XCTAssertTrue(lightness.contains(light(0.5, 0.97)), "\(name): \(light(0.5, 0.97))")
        }
        keep("sheet dark phone")
    }
}
