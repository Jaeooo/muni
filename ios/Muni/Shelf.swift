import Foundation
import Observation

struct Book: Identifiable, Hashable {
    let url: URL

    // Korean names may come in letters taken apart.
    var id: String { url.lastPathComponent.precomposedStringWithCanonicalMapping }
    var title: String {
        url.deletingPathExtension().lastPathComponent.precomposedStringWithCanonicalMapping
    }
    var kind: String { url.pathExtension.lowercased() }
    /// As the cover names it.
    var kindName: String { ["md", "markdown"].contains(kind) ? "Markdown" : kind.uppercased() }
}

/// The books are the files in the app's own folder, which the Files app shows as well. Only where
/// the reader was in each is kept beside them.
@Observable
final class Shelf {
    static let kinds: Set<String> = ["epub", "pdf", "md", "markdown", "txt"]

    private(set) var books: [Book] = []
    /// The `picture` that a book begins with as a data URL, once it has been opened.
    /// shortcut: small pictures in the settings file; files of their own for hundreds of books.
    private(set) var covers: [String: [String: String]] = [:]
    @ObservationIgnored private let folder = URL.documentsDirectory
    @ObservationIgnored private let store = UserDefaults.standard

    init() {
        #if DEBUG
        // The UI test names a folder of the Mac, which only a simulator can read.
        if let samples = store.string(forKey: "samples") { fill(from: URL(filePath: samples)) }
        #endif
        covers = store.dictionary(forKey: "covers") as? [String: [String: String]] ?? [:]
        reload()
    }

    /// The last read first, then by name.
    func reload() {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        let opened = store.dictionary(forKey: "opened") as? [String: Double] ?? [:]
        books = files.map(Book.init).filter { Self.kinds.contains($0.kind) }.sorted {
            let (a, b) = (opened[$0.id] ?? 0, opened[$1.id] ?? 0)
            return a == b ? $0.title.localizedStandardCompare($1.title) == .orderedAscending : a > b
        }
    }

    /// Copies a file onto the shelf, unless it is there already.
    func add(_ url: URL) throws -> Book {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard Self.kinds.contains(url.pathExtension.lowercased()) else {
            throw CocoaError(.fileReadUnsupportedScheme)
        }
        let files = FileManager.default
        let parent = url.deletingLastPathComponent().resolvingSymlinksInPath()
        if parent == folder.resolvingSymlinksInPath() { return Book(url: url) }

        let name = url.deletingPathExtension().lastPathComponent
        var target = folder.appending(path: url.lastPathComponent)
        var number = 2
        while files.fileExists(atPath: target.path) {
            if files.contentsEqual(atPath: url.path, andPath: target.path) { return Book(url: target) }
            target = folder.appending(path: "\(name) \(number).\(url.pathExtension)")
            number += 1
        }
        try files.copyItem(at: url, to: target)
        // Mail and AirDrop leave their copy in the app's inbox.
        if parent.lastPathComponent == "Inbox" { try? files.removeItem(at: url) }
        reload()
        return Book(url: target)
    }

    func remove(_ book: Book) {
        try? FileManager.default.removeItem(at: book.url)
        set(nil, for: book, in: "places")
        set(nil, for: book, in: "opened")
        keepCover(nil, of: book)
        reload()
    }

    func opened(_ book: Book) {
        set(Date.now.timeIntervalSince1970, for: book, in: "opened")
        reload()
    }

    /// Where the reader was: what the page of the book said, or the page of a PDF.
    func place(of book: Book) -> [String: Any]? {
        store.dictionary(forKey: "places")?[book.id] as? [String: Any]
    }

    func keep(_ place: [String: Any], of book: Book) {
        set(place, for: book, in: "places")
    }

    func keepCover(_ cover: [String: String]?, of book: Book) {
        covers[book.id] = cover
        store.set(covers, forKey: "covers")
    }

    private func set(_ value: Any?, for book: Book, in key: String) {
        var all = store.dictionary(forKey: key) ?? [:]
        all[book.id] = value
        store.set(all, forKey: key)
    }

    #if DEBUG
    private func fill(from samples: URL) {
        let files = FileManager.default
        for old in (try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
            try? files.removeItem(at: old)
        }
        for key in ["places", "opened", "covers", "size", "serif", "theme", "plain"] { store.removeObject(forKey: key) }
        for file in (try? files.contentsOfDirectory(at: samples, includingPropertiesForKeys: nil)) ?? [] {
            try? files.copyItem(at: file, to: folder.appending(path: file.lastPathComponent))
        }
    }
    #endif
}
