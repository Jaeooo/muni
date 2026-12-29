import XCTest

/// Takes the pictures for the App Store, with the books of ios/store/books.
/// .github/workflows/ios-shots.yml runs it, on the phone and the iPad that the store asks for.
final class ShotsTests: AppTests {
    private struct Words {
        /// The last one is opened first, so that the first one stands first on the shelf.
        let books: [String]
        let chapter, contents, display, close, paper, dark, light: String
    }

    func testKorean() {
        take("ko", Words(
            books: [
                "이상한 나라의 앨리스", "파동과 빛", "오만과 편견", "미적분 노트", "셜록 홈스", "모비 딕",
                "타임머신", "통계 기초", "프랑켄슈타인", "리스본 여행", "오디세이아", "읽을 책",
            ],
            chapter: "토끼 굴 속으로", contents: "목차", display: "보기", close: "닫기",
            paper: "종이", dark: "어둡게", light: "밝게"))
    }

    func testEnglish() {
        take("en", Words(
            books: [
                "Alice in Wonderland", "Waves and Light", "Pride and Prejudice", "Calculus Notes",
                "Sherlock Holmes", "Moby-Dick", "The Time Machine", "Statistics Basics",
                "Frankenstein", "Trip to Lisbon", "The Odyssey", "Reading List",
            ],
            chapter: "Down the Rabbit-Hole", contents: "Contents", display: "Display", close: "Close",
            paper: "Paper", dark: "Dark", light: "Light"))
    }

    private func take(_ language: String, _ words: Words) {
        app.launchArguments = [
            "-AppleLanguages", "(\(language))", "-serif", "YES",
            "-samples", folder.appending(path: "store/books/\(language)").path,
        ]
        // Not from Safari, whose name would stay in the corner.
        XCUIDevice.shared.press(.home)
        sleep(2)
        app.launch()
        // A book has its cover once it was opened.
        for book in words.books.reversed() {
            open(book)
            wait(for: "1 / ")
            sleep(1)
            press(words.close)
            XCTAssertTrue(app.buttons[book].waitForExistence(timeout: 30))
            sleep(1)
        }
        sleep(2)
        keep("shelf")

        open(words.books[0])
        wait(for: "1 / ")
        press(words.contents)
        sleep(2)
        keep("contents")
        app.buttons[words.chapter].firstMatch.tap()
        wait(for: "2 / ")
        sleep(2)
        hideControls()
        keep("reading")
        press(words.display)
        choose(words.paper)
        keep("display")
        choose(words.light)
        close(words)

        open(words.books[1])
        wait(for: "1 / ")
        tap(0.95)
        wait(for: "2 / ")
        tap(0.95)
        wait(for: "3 / ")
        tap(0.5)
        XCTAssertTrue(app.sliders.firstMatch.waitForExistence(timeout: 30))
        sleep(2)
        keep("pdf")
        app.buttons[words.close].tap()

        open(words.books[3])
        wait(for: "1 / ")
        press(words.display)
        choose(words.dark)
        // Beside the sheet.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        sleep(2)
        hideControls()
        keep("notes")
    }

    private func choose(_ theme: String) {
        app.buttons[theme].tap()
        sleep(2)
    }

    private func hideControls() {
        if app.sliders.firstMatch.exists || app.buttons.count > 0 { tap(0.5) }
        sleep(2)
        XCTAssertFalse(app.sliders.firstMatch.exists)
    }

    private func close(_ words: Words) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        sleep(2)
        app.buttons[words.close].tap()
        sleep(1)
    }
}
