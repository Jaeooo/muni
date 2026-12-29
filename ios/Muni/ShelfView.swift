import PDFKit
import SwiftUI
import UniformTypeIdentifiers

struct ShelfView: View {
    let shelf: Shelf
    @State private var reading: Book?
    @State private var choosing = false
    @State private var removing: Book?
    @State private var problem: String?
    @Environment(\.scenePhase) private var phase
    @Environment(\.colorScheme) private var scheme

    private static let types = Shelf.kinds.compactMap { UTType(filenameExtension: $0) }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 100, maximum: 160), spacing: 20, alignment: .top)],
                    spacing: 28
                ) {
                    ForEach(shelf.books) { book in
                        Button { reading = book } label: { BookCover(book: book, shelf: shelf) }
                            .buttonStyle(.plain)
                            .accessibilityLabel(book.title)
                            .contextMenu {
                                ShareLink(item: book.url)
                                Button("지우기", systemImage: "trash", role: .destructive) {
                                    removing = book
                                }
                            }
                    }
                }
                .padding(20)
            }
            // Apart from the covers, which are white without a picture.
            .background(Color(uiColor: .systemGroupedBackground))
            .overlay {
                if shelf.books.isEmpty {
                    ContentUnavailableView {
                        Label("아직 파일이 없어요", systemImage: "doc.text")
                    } description: {
                        Text("PDF, EPUB, Markdown, TXT 파일을 읽을 수 있어요.")
                    } actions: {
                        Button("파일 가져오기") { choosing = true }.buttonStyle(.bordered)
                    }
                }
            }
            .navigationTitle("문서")
            .toolbar {
                Button("파일 가져오기", systemImage: "plus") { choosing = true }
            }
        }
        .tint(.primary)
        .fileImporter(
            isPresented: $choosing, allowedContentTypes: Self.types, allowsMultipleSelection: true
        ) { result in
            guard case .success(let urls) = result else { return }
            for url in urls { add(url) }
        }
        .onOpenURL { url in
            if let book = add(url) { reading = book }
        }
        // Files may have come through the Files app.
        .onChange(of: phase) { if phase == .active { shelf.reload() } }
        .fullScreenCover(item: $reading) { book in
            // Another file opened from outside takes this one's place.
            ReaderView(book: book, shelf: shelf, phone: scheme).id(book.id)
        }
        .alert(
            "이 파일을 지울까요?",
            isPresented: .init(get: { removing != nil }, set: { if !$0 { removing = nil } }),
            presenting: removing
        ) { book in
            Button("지우기", role: .destructive) { shelf.remove(book) }
            Button("취소", role: .cancel) {}
        } message: { _ in
            Text("Muni 폴더에 있는 사본이 지워져요. 원래 파일은 그대로 있어요.")
        }
        .alert("파일을 가져오지 못했어요", isPresented: .init(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
        } message: {
            Text(problem ?? "")
        }
    }

    @discardableResult
    private func add(_ url: URL) -> Book? {
        do {
            return try shelf.add(url)
        } catch {
            problem = url.lastPathComponent
            return nil
        }
    }
}

/// The first page of a PDF or how a book begins; its name before it was opened.
private struct BookCover: View {
    let book: Book
    let shelf: Shelf
    @State private var picture: UIImage?

    private var cover: [String: String]? { shelf.covers[book.id] }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Color(uiColor: .secondarySystemGroupedBackground)
                .aspectRatio(5 / 7, contentMode: .fit)
                .overlay(alignment: .topLeading) {
                    if let picture {
                        Image(uiImage: picture).resizable().scaledToFill()
                    } else if let text = cover?["text"], !text.isEmpty {
                        Text(text).font(.system(size: 7)).lineSpacing(2.5).padding(10)
                    } else {
                        VStack(alignment: .leading) {
                            Text(book.title).font(.system(size: 14, weight: .semibold)).lineLimit(5)
                            Spacer()
                            Text(book.kind.uppercased()).font(.system(size: 10)).foregroundStyle(.secondary)
                        }
                        .padding(12)
                    }
                }
                .clipShape(.rect(cornerRadius: 6))
                .overlay { RoundedRectangle(cornerRadius: 6).stroke(.primary.opacity(0.12), lineWidth: 0.5) }
            Text(book.title).font(.footnote).lineLimit(2).multilineTextAlignment(.leading)
        }
        .contentShape(.rect)
        .task(id: cover?["picture"]) {
            if let address = cover?["picture"].flatMap(URL.init(string:)) {
                picture = (try? Data(contentsOf: address)).flatMap(UIImage.init(data:))
            } else if book.kind == "pdf" {
                let url = book.url
                picture = await Task.detached {
                    PDFDocument(url: url)?.page(at: 0)?
                        .thumbnail(of: CGSize(width: 480, height: 672), for: .cropBox)
                }.value
            }
        }
    }
}
