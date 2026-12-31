import XCTest

final class LongTests: AppTests {
    private var taps = 0

    /// Taps the middle, which brings the controls or hides them. A busy simulator can lose a tap:
    /// only one that the app never got is made again.
    private func controls(_ there: Bool) {
        let button = app.buttons["목차"]
        let came = { there ? button.waitForExistence(timeout: 30) : button.waitForNonExistence(timeout: 30) }
        tap(0.5)
        taps += 1
        if came() { return }
        let seen = page.value as? String ?? ""
        XCTAssertEqual(seen.components(separatedBy: "tap ").count - 1, taps - 1, "the tap did nothing: \(seen)")
        print("A long book: a tap was lost: \(seen)")
        tap(0.5)
        XCTAssertTrue(came(), "\(page.value ?? "")")
    }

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
            controls(true)
            controls(false)
        }
        controls(true)
        app.buttons["목차"].tap()
        app.buttons["5장. 강가의 아침"].tap()
        XCTAssertTrue(page(becomes: NSPredicate(format: "NOT label BEGINSWITH '1 / '")))
    }

    /// How long a long book takes to come, without a look at the app meanwhile: that slows it down.
    func testHowLongALongBookTakes() {
        for (name, check) in [
            ("all of it", ""),
            ("three chapters drawn", "document.querySelectorAll('#book > .chapter').forEach((c, i) => { if (i > 2) c.style.visibility = 'hidden' }); return 'hidden '"),
        ] {
            app.launchEnvironment["CHECK"] = check.isEmpty ? nil : check
            app.launch()
            open("긴 책")
            sleep(40)
            print("A long book: \(name): \(page.exists ? page.label : "no page") \(page.value ?? "")")
            app.terminate()
        }
    }

    /// Pictures one after the other: a page is hidden or whole, never a part of it.
    func testNoPartOfAPageIsShown() {
        app.launch()
        open("긴 책")
        for number in 1...12 { keep("opening \(number)") }
        wait(for: "1 / ", timeout: 90)
        app.terminate()

        // A tap while the book is being opened turns no page: there was a page 0.
        app.launch()
        open("긴 책")
        let loading = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'loading'")).firstMatch
        XCTAssertTrue(loading.waitForExistence(timeout: 30))
        tap(0.9)
        print("A long book: tapped while loading: \(loading.exists)")
        tap(0.1)
        wait(for: "1 / ", timeout: 90)
        tap(0.9)
        wait(for: "2 / ")

        press("목차")
        app.buttons["5장. 강가의 아침"].tap()
        sleep(2)
        let upright = page.label
        XCUIDevice.shared.orientation = .landscapeLeft
        for number in 1...8 { keep("turning \(number)") }
        let start = Date.now
        XCTAssertTrue(page(becomes: NSPredicate(format: "label != %@", upright)))
        print("A long book: turned after \(Date.now.timeIntervalSince(start)) s, \(page.label)")
        keep("turned")
    }
}
