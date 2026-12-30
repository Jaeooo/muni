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
        GeometryReader { room in
            let isLarge = Muni.isLarge(room.size)
            let side = isLarge ? 56.0 : 24
            VStack(spacing: 0) {
                heading(isLarge: isLarge).padding(.horizontal, side)
                if shelf.books.isEmpty {
                    Button { choosing = true } label: {
                        Notice(text: String(localized: "서재가 비어 있어요"), theme: theme)
                    }
                    .buttonStyle(Press.row)
                    .accessibilityHint("파일 가져오기")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        covers(isLarge: isLarge, inRow: room.size.width >= 600 ? 5 : 3)
                            .padding(.horizontal, side).padding(.bottom, 24)
                            // Only a book more or less. A new order comes about behind an open book.
                            .animation(Motion.move, value: shelf.books.count)
                    }
                }
            }
        }
        .background(theme.ground)
        .foregroundStyle(theme.ink)
        .tint(theme.ink)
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

    private var theme: Theme { scheme == .dark ? .dark : .light }

    private func heading(isLarge: Bool) -> some View {
        HStack {
            HStack(spacing: isLarge ? 14 : 10) {
                Text("서재").font(.serif(isLarge ? 38 : 30, bold: true))
                Text(verbatim: "\(shelf.books.count)").font(.serif(isLarge ? 38 : 30))
                    .foregroundStyle(theme.muted.opacity(0.75))
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer()
            // Its line ends where the covers do.
            IconButton(icon: .plus, label: "파일 가져오기") { choosing = true }.padding(.trailing, -10)
        }
        .padding(.top, isLarge ? 24 : 8).padding(.bottom, isLarge ? 24 : 14)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func covers(isLarge: Bool, inRow: Int) -> some View {
        let gap = isLarge ? 28.0 : 18
        return LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: gap), count: inRow),
            spacing: gap
        ) {
            ForEach(shelf.books) { book in
                Button { reading = book } label: {
                    BookCover(book: book, shelf: shelf, theme: theme, isLarge: isLarge)
                }
                .buttonStyle(Press.tile)
                .accessibilityLabel(book.title)
                .contextMenu {
                    ShareLink(item: book.url)
                    Button("지우기", systemImage: "trash", role: .destructive) { removing = book }
                }
            }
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

/// The first page of a PDF or the picture that a book begins with; its name if there is none.
private struct BookCover: View {
    let book: Book
    let shelf: Shelf
    let theme: Theme
    let isLarge: Bool
    @State private var picture: UIImage?

    private var cover: [String: String]? { shelf.covers[book.id] }

    var body: some View {
        theme.cover
            .aspectRatio(5 / 7, contentMode: .fit)
            .overlay(alignment: .topLeading) {
                if let picture {
                    Image(uiImage: picture).resizable().scaledToFill()
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(book.title).font(.serif(isLarge ? 20 : 15, bold: true))
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Text(verbatim: book.kindName).font(isLarge ? .caption : .caption2)
                            .foregroundStyle(theme.muted)
                    }
                    .padding(isLarge ? 16 : 11)
                }
            }
            .clipped()
            // A white page would have no edge on the white ground.
            .overlay { if picture != nil { Rectangle().strokeBorder(theme.line, lineWidth: 0.5) } }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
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
