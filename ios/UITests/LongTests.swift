import XCTest

final class LongTests: AppTests {
    func testALongBook() {
        app.launch()
        open("긴 책")
        let start = Date.now
        wait(for: "1 / ", timeout: 90)
        print("A long book: \(page.label) in \(Date.now.timeIntervalSince(start)) s")
        sleep(5)
        print("A long book: \(page.label) \(page.value ?? "")")
        keep("long book")
        // The controls come and go with each tap, also while the phone is busy with a long book.
        for _ in 1...3 {
            tap(0.5)
            XCTAssertTrue(app.buttons["목차"].waitForExistence(timeout: 30), "\(page.value ?? "")")
            tap(0.5)
            XCTAssertTrue(app.buttons["목차"].waitForNonExistence(timeout: 30), "\(page.value ?? "")")
        }
        press("목차")
        app.buttons["5장. 강가의 아침"].tap()
        XCTAssertTrue(page(becomes: NSPredicate(format: "NOT label BEGINSWITH '1 / '")))
    }
}
