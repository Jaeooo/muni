import PDFKit
import SwiftUI

struct PDFPage: UIViewRepresentable {
    let book: Book
    let shelf: Shelf
    let reader: Reader
    let ground: Color

    func makeCoordinator() -> Coordinator { Coordinator(book: book, shelf: shelf, reader: reader) }

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.displayMode = .singlePage
        view.displayDirection = .horizontal
        view.usePageViewController(true)
        view.pageShadowsEnabled = false
        view.autoScales = true
        context.coordinator.open(in: view)
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        view.backgroundColor = UIColor(ground)
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private let book: Book
        private let shelf: Shelf
        private let reader: Reader
        private var places: [PDFDestination] = []
        private weak var view: PDFView?

        init(book: Book, shelf: Shelf, reader: Reader) {
            (self.book, self.shelf, self.reader) = (book, shelf, reader)
        }

        func open(in view: PDFView) {
            self.view = view
            let document = PDFDocument(url: book.url)
            // After the update of the view that this is part of.
            DispatchQueue.main.async { [self] in
                guard let document, !document.isLocked, document.pageCount > 0 else {
                    reader.problem = document?.isLocked == true
                        ? String(localized: "암호가 걸린 파일은 아직 열 수 없어요") : String(localized: "파일을 열지 못했어요")
                    return
                }
                view.document = document
                let last = shelf.place(of: book)?["page"] as? Int ?? 0
                if let page = document.page(at: min(last, document.pageCount - 1)) { view.go(to: page) }
                if let root = document.outlineRoot { read(root, level: 1) }
                NotificationCenter.default.addObserver(
                    self, selector: #selector(turned), name: .PDFViewPageChanged, object: view)
                turned()
            }
            let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
            tap.delegate = self
            view.addGestureRecognizer(tap)
            reader.turn = { [weak view] in $0 > 0 ? view?.goToNextPage(nil) : view?.goToPreviousPage(nil) }
            reader.go = { [weak self] in
                guard let self, let page = places[$0].page else { return }
                self.view?.go(to: page)
            }
            reader.jump = { [weak view] in
                if let page = view?.document?.page(at: $0) { view?.go(to: page) }
            }
        }

        private func read(_ outline: PDFOutline, level: Int) {
            for n in 0..<outline.numberOfChildren {
                guard let child = outline.child(at: n) else { continue }
                let place = child.destination ?? (child.action as? PDFActionGoTo)?.destination
                if let place, let title = child.label, !title.isEmpty {
                    reader.contents.append(.init(id: places.count, title: title, level: level))
                    places.append(place)
                    reader.starts.append(place.page.flatMap { view?.document?.index(for: $0) } ?? 0)
                }
                read(child, level: level + 1)
            }
        }

        @objc private func turned() {
            guard let view, let document = view.document, let page = view.currentPage else { return }
            reader.page = document.index(for: page)
            reader.pages = document.pageCount
            shelf.keep(["page": reader.page], of: book)
        }

        @objc private func tapped(_ tap: UITapGestureRecognizer) {
            guard let view else { return }
            let point = tap.location(in: view)
            if view.areaOfInterest(for: point).contains(.linkArea) { return }
            reader.tap(x: point.x / view.bounds.width, y: point.y / view.bounds.height)
        }

        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool { true }
    }
}
