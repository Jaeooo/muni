import XCTest

final class ReadingTests: AppTests {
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

        press("목차")
        keep("contents")
        // Right after the cover, with no empty page between.
        XCTAssertEqual(app.buttons["1장. 강가의 아침"].value as? String, "2")
        app.buttons["3장. 강가의 아침"].tap()
        XCTAssertTrue(page(becomes: NSPredicate(format: "NOT label BEGINSWITH '2 / '")))
        let place = page.label

        press("보기")
        app.buttons["고딕"].tap()
        app.buttons["종이"].tap()
        keep("style")
        app.buttons["명조"].tap()
        // Beside the sheet, which closes it.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
        app.buttons["닫기"].tap()
        open("강가의 아침")
        wait(for: place)
    }

    func testOtherKinds() {
        app.launchArguments += ["-theme", "dark"]
        app.launch()
        for name in ["읽기 좋은 문서", "짧은 메모", "알파"] {
            open(name)
            wait(for: "1 / ")
            // No white page before the dark one.
            if name != "알파" { XCTAssertLessThan(light(0.02, 0.3), 0.3, name) }
            keep(name)
            tap(0.9)
            wait(for: "2 / ")
            press("닫기")
        }
    }

    /// Taps that come while the page is still turning count, too.
    func testManyTaps() {
        app.launch()
        open("강가의 아침")
        wait(for: "1 / ")
        for _ in 1...8 { tap(0.9) }
        wait(for: "9 / ")
        sleep(3)
        XCTAssertTrue(page.label.hasPrefix("9 / "), page.label)
        for _ in 1...3 { tap(0.1) }
        wait(for: "6 / ")
    }

    func testAPDFIsMadeLargerAndTurned() {
        app.launch()
        open("알파")
        wait(for: "1 / 5")
        app.swipeLeft()
        wait(for: "2 / 5")
        app.pinch(withScale: 2, velocity: 2)
        keep("pdf larger")
        app.pinch(withScale: 0.3, velocity: -2)
        tap(0.9)
        wait(for: "3 / 5")
    }

    func testTheLookOfABookCanBeTurnedOff() {
        app.launch()
        open("서식 있는 책")
        wait(for: "1 / ")
        tap(0.9)
        wait(for: "2 / ")
        keep("book look")
        press("목차")
        // Right after the cover, with no empty page between.
        XCTAssertEqual(app.buttons["1장. 강가의 아침"].value as? String, "2")
        app.buttons["1장. 강가의 아침"].tap()
        press("보기")
        let plain = app.switches["무늬 스타일로 보기"]
        XCTAssertTrue(plain.waitForExistence(timeout: 10))
        XCTAssertEqual(plain.value as? String, "0")
        plain.tap()
        XCTAssertEqual(plain.value as? String, "1")
        sleep(2)
        keep("look setting")
        app.buttons["어둡게"].tap()
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
        sleep(1)
        keep("book in the look of Muni")
        // The controls are still there after a panel.
        app.buttons["보기"].tap()
        XCTAssertTrue(plain.waitForExistence(timeout: 10))
        plain.tap()
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
        sleep(2)
        keep("book look dark")
        app.buttons["닫기"].tap()
        // Nothing to turn off.
        open("강가의 아침")
        wait(for: "1 / ")
        press("보기")
        XCTAssertTrue(app.buttons["어둡게"].waitForExistence(timeout: 10))
        XCTAssertFalse(plain.exists)
    }

    func testABookMadeForMuniKeepsItsLook() {
        app.launch()
        open("꾸민 책")
        wait(for: "1 / ")
        tap(0.9)
        wait(for: "2 / ")
        keep("own look")
    }
}
