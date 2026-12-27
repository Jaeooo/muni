import XCTest

final class LongTests: AppTests {
    func testALongBook() {
        app.launch()
        open("긴 책")
        let start = Date.now
        wait(for: "1 / ", timeout: 90)
        print("A long book: \(page.label) in \(Date.now.timeIntervalSince(start)) s")
        sleep(5)
        print("A long book: \(page.value ?? "")")
        press("목차")
        app.buttons["5장. 강가의 아침"].tap()
        XCTAssertTrue(page(becomes: NSPredicate(format: "NOT label BEGINSWITH '1 / '")))
    }
}
