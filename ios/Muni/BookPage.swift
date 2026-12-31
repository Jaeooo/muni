import SwiftUI
import WebKit

/// Everything but a PDF: ios/web lays the book out in pages side by side, and the web view's own
/// scrolling turns them.
struct BookPage: UIViewRepresentable {
    let book: Book
    let shelf: Shelf
    let reader: Reader
    let style: ReadingStyle

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let owner = context.coordinator
        let configuration = WKWebViewConfiguration()
        // A book's own scripts never run; the app's run in a world that a book cannot see.
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.setURLSchemeHandler(owner, forURLScheme: "muni")
        let content = configuration.userContentController
        content.add(owner, contentWorld: .defaultClient, name: "muni")
        let script = Bundle.main.url(forResource: "web/reader", withExtension: "js")!
        content.addUserScript(WKUserScript(
            source: (try? String(contentsOf: script, encoding: .utf8)) ?? "",
            injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: .defaultClient))

        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = owner
        view.isOpaque = false
        view.scrollView.isPagingEnabled = true
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.scrollView.showsHorizontalScrollIndicator = false
        view.scrollView.showsVerticalScrollIndicator = false
        view.scrollView.alwaysBounceVertical = false
        let tap = UITapGestureRecognizer(target: owner, action: #selector(Coordinator.tapped))
        tap.delegate = owner
        view.addGestureRecognizer(tap)
        view.scrollView.panGestureRecognizer.addTarget(owner, action: #selector(Coordinator.dragged))
        owner.view = view
        reader.turn = { [weak owner] in owner?.turn($0) }
        reader.go = { [weak owner] in owner?.go($0) }
        reader.jump = { [weak owner] in owner?.jump($0) }
        view.load(URLRequest(url: URL(string: "muni://reader/reader.html")!))
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        view.backgroundColor = UIColor(style.theme.ground)
        context.coordinator.restyle(style)
    }

    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
        view.configuration.userContentController.removeScriptMessageHandler(
            forName: "muni", contentWorld: .defaultClient)
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler,
        WKURLSchemeHandler, UIGestureRecognizerDelegate
    {
        private let book: Book
        private let shelf: Shelf
        private let reader: Reader
        private var style: ReadingStyle
        /// The style that the page has; nil until the book is open.
        private var shown: ReadingStyle?
        weak var view: WKWebView?
        #if DEBUG
        /// For the UI test: how long a book takes to come.
        private let began = Date.now
        #endif
        /// The page that a tap is turning to. What the page tells on the way there is not a place.
        private var turning: (page: Int, until: Date)?

        init(_ page: BookPage) {
            (book, shelf, reader, style) = (page.book, page.shelf, page.reader, page.style)
        }

        func call(_ code: String, _ values: [String: Any] = [:], then: ((Result<Any, Error>) -> Void)? = nil) {
            view?.callAsyncJavaScript(
                code, arguments: values, in: nil, in: .defaultClient, completionHandler: then)
        }

        func restyle(_ style: ReadingStyle) {
            self.style = style
            guard let shown, shown != style else { return }
            self.shown = style
            let again = shown.plain != style.plain
            // Another look opens the book again. Not at once: SwiftUI is still drawing.
            if again { Task { @MainActor in reader.ready = false } }
            call("await muni.restyle(style); return true", ["style": style.values]) { [weak self] _ in
                if again { self?.reveal() }
            }
        }

        func go(_ entry: Int) {
            turning = nil
            call("muni.go(entry); return true", ["entry": entry])
        }

        /// Not by the scroll view, which would show a page far away before it is drawn.
        func jump(_ page: Int) {
            turning = nil
            reader.page = page
            call("muni.jump(page); return true", ["page": page])
        }

        /// Shows the page once it is drawn: WebKit draws it in pieces, from the left.
        private func reveal() {
            #if DEBUG
            reader.check += "opened \(Int(Date.now.timeIntervalSince(began) * 1000)) "
            #endif
            view?.takeSnapshot(with: nil) { [weak self, reader] _, _ in
                #if DEBUG
                if let self { reader.check += "shown \(Int(Date.now.timeIntervalSince(self.began) * 1000)) " }
                #endif
                withAnimation(Motion.fade) { reader.ready = true }
            }
        }

        func turn(_ by: Int) { move(to: reader.page + by, animated: !UIAccessibility.isReduceMotionEnabled) }

        func move(to page: Int, animated: Bool) {
            guard reader.ready, let scroll = view?.scrollView, scroll.bounds.width > 0 else { return }
            let page = min(max(page, 0), reader.pages - 1)
            // At once, so that a second tap during the turn goes one page further.
            reader.page = page
            turning = (page, .now + 2)
            call("muni.turning(page); return true", ["page": page])
            scroll.setContentOffset(CGPoint(x: Double(page) * scroll.bounds.width, y: 0), animated: animated)
        }

        @objc func dragged(_ pan: UIPanGestureRecognizer) {
            if pan.state == .began { turning = nil }
        }

        @objc func tapped(_ tap: UITapGestureRecognizer) {
            guard let view else { return }
            let point = tap.location(in: view)
            let (x, y) = (point.x / view.bounds.width, point.y / view.bounds.height)
            #if DEBUG
            reader.check += "tap "
            #endif
            call("return muni.isTaken(x, y)", ["x": point.x, "y": point.y]) { [reader] result in
                #if DEBUG
                reader.check += "answer \(result) "
                #endif
                if case .success(let taken) = result, taken as? Bool == true { return }
                reader.tap(x: x, y: y)
            }
        }

        /// A touch that stops a moving page is no tap.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard let scroll = view?.scrollView else { return true }
            let still = !scroll.isDragging && !scroll.isDecelerating
            #if DEBUG
            reader.check += still ? "touch " : "moving "
            #endif
            return still
        }

        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool { true }

        func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
            let style = style
            call(
                "return await muni.open(name, 'muni://reader/book', style, place ?? undefined)",
                [
                    "name": book.id, "style": style.values,
                    "place": shelf.place(of: book) ?? NSNull(),
                ]
            ) { [weak self] result in
                guard let self else { return }
                switch result {
                case .success(let value):
                    let opened = value as? [String: Any] ?? [:]
                    shelf.keepCover(opened["cover"] as? [String: String], of: book)
                    reader.contents = (opened["toc"] as? [[String: Any]] ?? []).enumerated().map {
                        .init(id: $0, title: $1["title"] as? String ?? "", level: $1["level"] as? Int ?? 1)
                    }
                    reader.hasLook = opened["look"] as? Bool ?? false
                    shown = style
                    restyle(self.style)
                    reveal()
                case .failure:
                    reader.problem = String(localized: "파일을 열지 못했어요")
                }
            }
        }

        /// iOS may take the page's memory while the app is away.
        func webViewWebContentProcessDidTerminate(_ view: WKWebView) {
            shown = nil
            reader.ready = false
            view.reload()
        }

        func webView(
            _ view: WKWebView, decidePolicyFor action: WKNavigationAction,
            decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
        ) {
            decisionHandler(action.request.url?.absoluteString == "muni://reader/reader.html" ? .allow : .cancel)
        }

        func userContentController(_ content: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any] else { return }
            if let place = body["place"] as? [String: Any] {
                // Other pages than before, as on a screen turned on its side, count at once.
                if let turning, turning.until > .now, place["pages"] as? Int == reader.pages,
                    place["page"] as? Int != turning.page { return }
                turning = nil
                reader.page = place["page"] as? Int ?? 0
                reader.pages = place["pages"] as? Int ?? 1
                shelf.keep(place, of: book)
                #if DEBUG
                if let check = ProcessInfo.processInfo.environment["CHECK"] {
                    call(check) { [reader] in reader.check = (try? $0.get()) as? String ?? "no answer" }
                }
                #endif
            } else if body["ready"] != nil {
                if shown != nil { reveal() }
            } else if let starts = body["starts"] as? [Int] {
                reader.starts = starts
            } else if let step = body["step"] as? String {
                #if DEBUG
                reader.check += step + " "
                #endif
            } else if let link = (body["link"] as? String).flatMap(URL.init(string:)),
                ["http", "https", "mailto"].contains(link.scheme?.lowercased())
            {
                UIApplication.shared.open(link)
            }
        }

        // The page's own files, and the book.
        func webView(_ view: WKWebView, start task: WKURLSchemeTask) {
            guard let url = task.request.url else { return }
            let file = url.path == "/book"
                ? book.url : Bundle.main.bundleURL.appending(path: "web\(url.path)")
            guard let data = try? Data(contentsOf: file, options: .mappedIfSafe) else {
                return task.didFailWithError(URLError(.fileDoesNotExist))
            }
            let types = ["html": "text/html", "css": "text/css", "woff2": "font/woff2"]
            let headers = [
                "Content-Type": types[url.pathExtension] ?? "application/octet-stream",
                "Content-Length": String(data.count),
            ]
            task.didReceive(HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers)!)
            task.didReceive(data)
            task.didFinish()
        }

        func webView(_ view: WKWebView, stop task: WKURLSchemeTask) {}
    }
}
