import Observation
import SwiftUI

struct ReadingStyle: Equatable {
    var size: Double
    var serif: Bool
    var theme: Theme
    /// An e-book in Muni's look instead of its own.
    var plain: Bool

    var values: [String: Any] {
        ["size": size, "serif": serif, "theme": theme.rawValue, "plain": plain]
    }
}

/// What the page of a book and the controls around it share.
@Observable
final class Reader {
    struct Entry: Identifiable {
        let id: Int
        let title: String
        let level: Int
    }

    var page = 0
    var pages = 0
    /// The page is drawn. Until then, and while a turned screen is laid out again, it is hidden.
    var ready = false
    var contents: [Entry] = []
    /// The page that each entry of the contents is on.
    var starts: [Int] = []
    var controls = false
    /// The book has a look of its own, which can be turned off.
    var hasLook = false
    var problem: String?
    #if DEBUG
    /// What the UI test's own look at the page found.
    var check = ""
    #endif
    /// One page on (1) or back (-1).
    @ObservationIgnored var turn: (Int) -> Void = { _ in }
    /// To an entry of the table of contents.
    @ObservationIgnored var go: (Int) -> Void = { _ in }
    /// To a page, counted from 0.
    @ObservationIgnored var jump: (Int) -> Void = { _ in }

    /// The entry that the reader is in.
    var current: Int? { starts.lastIndex { $0 <= page } }

    /// The sides turn the page. Only the middle of the screen shows the controls, so that a touch
    /// near the top or the bottom does not; all but the sides hides them. Both from 0 to 1.
    func tap(x: Double, y: Double) {
        if x < 0.25 || x > 0.75 {
            show(false)
            turn(x < 0.25 ? -1 : 1)
        } else {
            show(!controls && (0.25...0.75).contains(y))
        }
    }

    func show(_ controls: Bool) {
        guard controls != self.controls else { return }
        withAnimation(Motion.fade) { self.controls = controls }
    }
}

struct ReaderView: View {
    private enum Shown { case contents, display }
    private struct Room: Equatable {
        var side = 28.0
        var height = 700.0
        var isLarge = false

        init() {}
        init(_ view: GeometryProxy) {
            let (size, edges) = (view.size, view.safeAreaInsets)
            let screen = CGSize(
                width: size.width + edges.leading + edges.trailing,
                height: size.height + edges.top + edges.bottom)
            side = max(readingMargin(screen) - max(edges.leading, edges.trailing), 0)
            height = size.height
            isLarge = Muni.isLarge(screen)
        }
    }

    let book: Book
    let shelf: Shelf
    /// Whether the phone is dark. The view's own scheme is that of the theme, and stays so.
    let phone: ColorScheme
    @State private var reader = Reader()
    @State private var panel: Shown?
    @State private var room = Room()
    /// Where the sliders are held.
    @State private var heldPage: Double?
    @State private var heldSize: Double?
    @AppStorage("size") private var size = UIDevice.current.userInterfaceIdiom == .pad ? 20.0 : 18.0
    @AppStorage("serif") private var serif = true
    @AppStorage("theme") private var chosen: Theme?
    @AppStorage("plain") private var plain = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var theme: Theme { chosen ?? (phone == .dark ? .dark : .light) }

    var body: some View {
        ZStack {
            theme.ground
            if let problem = reader.problem {
                Notice(text: problem, theme: theme)
            } else if book.kind == "pdf" {
                PDFPage(book: book, shelf: shelf, reader: reader, ground: theme.ground)
            } else {
                BookPage(
                    book: book, shelf: shelf, reader: reader,
                    style: ReadingStyle(size: size, serif: serif, theme: theme, plain: plain))
                    .opacity(reader.ready ? 1 : 0)
                if !reader.ready {
                    // Over the book: there is no page to turn yet, but there is a way back.
                    Color.clear.contentShape(.rect)
                        .onTapGesture { reader.show(!reader.controls) }
                        .accessibilityHidden(true)
                    ProgressView()
                        #if DEBUG
                        .accessibilityIdentifier("loading \(reader.check)")
                        #endif
                }
            }
        }
        .ignoresSafeArea()
        .overlay(alignment: .top) {
            if (reader.controls && panel == nil) || reader.problem != nil { bar.transition(.opacity) }
        }
        .overlay(alignment: .bottom) {
            if reader.pages > 0 && (reader.ready || book.kind == "pdf") { pages }
        }
        .overlay { panels }
        .onGeometryChange(for: Room.self) { Room($0) } action: { new in
            if new != room && reader.ready { reader.ready = false }
            room = new
        }
        // Should the page not tell that it is laid out again.
        .task(id: reader.ready) {
            guard !reader.ready, reader.pages > 0 else { return }
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled { reader.ready = true }
        }
        // Always, so that the room for the page does not change with the controls.
        .statusBarHidden()
        .persistentSystemOverlays(reader.controls ? .automatic : .hidden)
        .foregroundStyle(theme.ink)
        .tint(theme.ink)
        // The rows and the bars have the same height with any letters.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .preferredColorScheme(theme.scheme)
        .sensoryFeedback(.selection, trigger: chosen)
        .sensoryFeedback(.selection, trigger: serif)
        .sensoryFeedback(.selection, trigger: plain)
        // One for each step of the size, none when the dot is let go.
        .sensoryFeedback(.selection, trigger: heldSize) { _, size in size != nil }
        .onAppear { shelf.opened(book) }
    }

    private var bar: some View {
        HStack(spacing: 2) {
            IconButton(icon: .back, label: "닫기") { dismiss() }
            Spacer()
            if !reader.contents.isEmpty {
                IconButton(icon: .contents, label: "목차") { show(.contents) }
            }
            if reader.problem == nil {
                Button { show(.display) } label: {
                    Text("가").font(.serif(19)).frame(width: 44, height: 44).contentShape(.rect)
                }
                .buttonStyle(Press.icon)
                .accessibilityLabel("보기")
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, room.isLarge ? 20 : 0)
        .background(theme.ground)
    }

    /// As high as the room that ios/web/reader.css leaves below the text.
    private var pages: some View {
        let page = Int(heldPage ?? Double(reader.page)) + 1
        return VStack(spacing: 0) {
            if reader.controls && reader.pages > 1 {
                ThinSlider(
                    label: "쪽", value: Double(reader.page + 1), range: 1...Double(reader.pages),
                    theme: theme,
                    held: .init(get: { heldPage.map { $0 + 1 } }, set: { heldPage = $0.map { $0 - 1 } })
                ) { reader.jump(Int($0) - 1) }
            } else {
                Spacer()
            }
            Text(verbatim: reader.controls ? "\(page) / \(reader.pages)" : "\(page)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(theme.muted)
                .frame(height: 24)
                .accessibilityLabel(Text(verbatim: "\(page) / \(reader.pages)"))
                .accessibilityIdentifier("page")
                #if DEBUG
                .accessibilityValue(reader.check)
                #endif
        }
        .padding(.horizontal, room.side)
        .frame(maxWidth: .infinity)
        .frame(height: 60)
        .background { if reader.controls { theme.ground.ignoresSafeArea(edges: .bottom) } }
        .allowsHitTesting(reader.controls)
    }

    private func show(_ panel: Shown?) {
        withAnimation(Motion.move) { self.panel = panel }
    }

    private var panels: some View {
        let transition: AnyTransition = reduceMotion ? .opacity : .move(edge: .bottom)
        return ZStack(alignment: .bottom) {
            if panel != nil {
                Color.clear.contentShape(.rect).ignoresSafeArea()
                    .onTapGesture { show(nil) }
                    .accessibilityHidden(true)
            }
            if panel == .contents { contents.transition(transition) }
            if panel == .display { display.transition(transition) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        // A panel on its way out takes no touch that is meant for the controls.
        .allowsHitTesting(panel != nil)
    }

    private var contents: some View {
        let current = reader.current
        return Panel(theme: theme, side: room.side) { show(nil) } heading: {
            Text(book.title).font(.serif(24, bold: true)).lineLimit(2)
                .padding(.top, 30).padding(.bottom, 20)
                .accessibilityAddTraits(.isHeader)
        } content: {
            ScrollViewReader { list in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(reader.contents) { entry in row(entry, isCurrent: entry.id == current) }
                    }
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                // As high as the list, up to most of the screen; the page above it closes the panel.
                .frame(height: min(Double(reader.contents.count) * 46, room.height * 0.72, room.height - 170))
                .onAppear { if let current { list.scrollTo(current, anchor: .center) } }
            }
        }
    }

    private func row(_ entry: Reader.Entry, isCurrent: Bool) -> some View {
        let page = reader.starts.indices.contains(entry.id) ? "\(reader.starts[entry.id] + 1)" : ""
        return Button {
            show(nil)
            reader.show(false)
            reader.go(entry.id)
        } label: {
            HStack(spacing: 16) {
                Text(entry.title).font(.serif(16, bold: isCurrent)).lineLimit(1)
                    .padding(.leading, Double(max(entry.level - 1, 0)) * 16)
                Spacer(minLength: 0)
                Text(verbatim: page).font(.footnote.monospacedDigit())
                    .foregroundStyle(isCurrent ? theme.ink : theme.muted)
            }
            .frame(height: 46)
            .contentShape(.rect)
        }
        .buttonStyle(Press.row)
        .accessibilityLabel(entry.title)
        .accessibilityValue(page)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    private var display: some View {
        Panel(theme: theme, side: room.side) { show(nil) } heading: {
            VStack(spacing: 24) {
                // The pages of a PDF are as they are.
                if book.kind != "pdf" {
                    HStack(spacing: 18) {
                        Text("가").font(.serif(14))
                        ThinSlider(
                            label: "글자 크기", value: size, range: 14...30, theme: theme, held: $heldSize
                        ) { size = $0 }
                        Text("가").font(.serif(24))
                    }
                    .frame(height: 44)
                    HStack(spacing: 12) {
                        tile("명조", isChosen: serif, ground: .clear) {
                            Text("오늘 읽는 책").font(.serif(16))
                        } choose: { serif = true }
                        tile("고딕", isChosen: !serif, ground: .clear) {
                            Text("오늘 읽는 책").font(.callout)
                        } choose: { serif = false }
                    }
                }
                HStack(spacing: 12) {
                    // As the phone is.
                    tile("자동", isChosen: chosen == nil, ground: Self.half) { Color.clear } choose: { chosen = nil }
                    ForEach(Theme.allCases, id: \.self) { theme in
                        tile(theme.label, isChosen: chosen == theme, ground: theme.ground) {
                            Text("가").font(.serif(20)).foregroundStyle(theme.ink)
                        } choose: { chosen = theme }
                    }
                }
                if reader.hasLook {
                    CheckRow(label: "무늬 스타일로 보기", isOn: plain, theme: theme) { plain.toggle() }
                        .padding(.vertical, -8)
                }
            }
            .padding(.top, 24).padding(.bottom, 6)
        } content: {
            EmptyView()
        }
    }

    private static let half = LinearGradient(
        stops: [.init(color: Theme.light.ground, location: 0.5), .init(color: Theme.dark.ground, location: 0.5)],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    private func tile(
        _ label: LocalizedStringKey, isChosen: Bool, ground: some ShapeStyle,
        @ViewBuilder sample: () -> some View, choose: @escaping () -> Void
    ) -> some View {
        Button(action: choose) {
            VStack(spacing: 8) {
                sample()
                    .frame(maxWidth: .infinity).frame(height: 64)
                    .background(ground, ignoresSafeAreaEdges: [])
                    .overlay {
                        Rectangle().strokeBorder(
                            isChosen ? theme.ink : theme.line, lineWidth: isChosen ? 1.5 : 1)
                    }
                Text(label).font(.caption.weight(isChosen ? .semibold : .regular))
                    .foregroundStyle(isChosen ? theme.ink : theme.muted)
            }
            .contentShape(.rect)
        }
        .buttonStyle(Press.tile)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
