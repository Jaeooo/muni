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
        for name in ["읽기 좋은 문서", "짧은 메모", "알파"] {
            open(name)
            wait(for: "1 / ")
            keep(name)
            tap(0.9)
            wait(for: "2 / ")
            tap(0.5)
            app.buttons["닫기"].tap()
        }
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

    func testABookMadeForMuniKeepsItsLook() {
        app.launch()
        open("꾸민 책")
        wait(for: "1 / ")
        tap(0.9)
        wait(for: "2 / ")
        keep("own look")
    }
}
