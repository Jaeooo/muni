import XCTest

/// The controls and how each screen looks.
final class LookTests: AppTests {
    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        XCUIDevice.shared.orientation = .portrait
    }

    func testTheSliderGoesToAPage() {
        app.launch()
        for (name, pages) in [("강가의 아침", 31), ("알파", 5)] {
            open(name)
            wait(for: "1 / \(pages)")
            tap(0.5)
            let slider = app.sliders.firstMatch
            XCTAssertTrue(slider.waitForExistence(timeout: 30))
            slider.adjust(toNormalizedSliderPosition: 1)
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
            // The sheet has the ground of the page; the page itself is dimmed behind it.
            let ground = light(0.5, 0.97)
            XCTAssertTrue(lightness.contains(ground), "\(name): \(ground)")
            keep("sheet \(name)")
        }
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
        press("목차")
        sleep(1)
        keep("sheet contents")
    }

    func testControlsInEachTheme() {
        for theme in ["sepia", "dark"] {
            app.launchArguments = ["-samples", folder.appending(path: "build/samples").path, "-theme", theme]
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
    }

    func testTheShelfInTheDarkAndEmpty() {
        XCUIDevice.shared.appearance = .dark
        app.launch()
        XCTAssertTrue(app.buttons["강가의 아침"].waitForExistence(timeout: 30))
        sleep(2)
        keep("shelf dark")
        XCTAssertLessThan(light(0.02, 0.6), 0.3)
        XCUIDevice.shared.appearance = .light
        app.launchArguments = ["-samples", "/no such folder"]
        app.launch()
        XCTAssertTrue(app.staticTexts["아직 파일이 없어요"].waitForExistence(timeout: 30))
        keep("shelf empty")
    }
}
