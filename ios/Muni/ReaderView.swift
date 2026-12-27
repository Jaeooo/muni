import Observation
import SwiftUI

enum Theme: String, CaseIterable {
    case light, sepia, dark

    var label: String {
        switch self {
        case .light: "밝게"
        case .sepia: "종이"
        case .dark: "어둡게"
        }
    }

    /// As in ios/web/reader.css.
    var ground: Color {
        switch self {
        case .light: .white
        case .sepia: Color(red: 248 / 255, green: 241 / 255, blue: 227 / 255)
        case .dark: Color(red: 18 / 255, green: 18 / 255, blue: 18 / 255)
        }
    }

    var scheme: ColorScheme { self == .dark ? .dark : .light }
}

struct ReadingStyle: Equatable {
    var size: Double
    var serif: Bool
    var theme: Theme

    var values: [String: Any] { ["size": size, "serif": serif, "theme": theme.rawValue] }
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
    var contents: [Entry] = []
    var controls = false
    var problem: String?
    #if DEBUG
    /// What the UI test's own look at the page found.
    var check = ""
    #endif
    /// One page on (1) or back (-1).
    @ObservationIgnored var turn: (Int) -> Void = { _ in }
    /// To an entry of the table of contents.
    @ObservationIgnored var go: (Int) -> Void = { _ in }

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
        withAnimation(.easeOut(duration: 0.15)) { self.controls = controls }
    }
}

struct ReaderView: View {
    let book: Book
    let shelf: Shelf
    @State private var reader = Reader()
    @State private var showsContents = false
    @State private var showsStyle = false
    @AppStorage("size") private var size = 18.0
    @AppStorage("serif") private var serif = false
    @AppStorage("theme") private var chosen: Theme?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    private var theme: Theme { chosen ?? (scheme == .dark ? .dark : .light) }

    var body: some View {
        ZStack {
            theme.ground
            if let problem = reader.problem {
                ContentUnavailableView(problem, systemImage: "book.closed")
            } else if book.kind == "pdf" {
                PDFPage(book: book, shelf: shelf, reader: reader, ground: theme.ground)
            } else {
                BookPage(
                    book: book, shelf: shelf, reader: reader,
                    style: ReadingStyle(size: size, serif: serif, theme: theme))
                if reader.pages == 0 {
                    ProgressView()
                        #if DEBUG
                        .accessibilityIdentifier("loading \(reader.check)")
                        #endif
                }
            }
        }
        .ignoresSafeArea()
        .overlay(alignment: .top) {
            if reader.controls || reader.problem != nil { bar.transition(.opacity) }
        }
        .overlay(alignment: .bottom) {
            if reader.pages > 0 {
                Text("\(reader.page + 1) / \(reader.pages)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 8)
                    .accessibilityIdentifier("page")
                    #if DEBUG
                    .accessibilityValue(reader.check)
                    #endif
                    .allowsHitTesting(false)
            }
        }
        // Always, so that the room for the page does not change with the controls.
        .statusBarHidden()
        .persistentSystemOverlays(reader.controls ? .automatic : .hidden)
        .tint(.primary)
        .sheet(isPresented: $showsContents) { contents }
        .sheet(isPresented: $showsStyle) { styles }
        .preferredColorScheme(chosen?.scheme)
        .onAppear { shelf.opened(book) }
    }

    private var bar: some View {
        HStack(spacing: 4) {
            Button("닫기", systemImage: "chevron.left") { dismiss() }.modifier(BarButton())
            Text(book.title).font(.subheadline.weight(.medium)).lineLimit(1)
                .frame(maxWidth: .infinity)
            if !reader.contents.isEmpty {
                Button("목차", systemImage: "list.bullet") { showsContents = true }.modifier(BarButton())
            }
            Button("보기", systemImage: "textformat.size") { showsStyle = true }.modifier(BarButton())
        }
        .padding(.horizontal, 8)
        .background(theme.ground)
        .overlay(alignment: .bottom) { Divider() }
    }

    private var contents: some View {
        NavigationStack {
            List(reader.contents) { entry in
                Button {
                    showsContents = false
                    reader.controls = false
                    reader.go(entry.id)
                } label: {
                    Text(entry.title).padding(.leading, Double(max(entry.level - 1, 0)) * 16)
                }
            }
            .listStyle(.plain)
            .navigationTitle("목차")
            .navigationBarTitleDisplayMode(.inline)
        }
        .tint(.primary)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var styles: some View {
        VStack(spacing: 20) {
            Picker("테마", selection: .init(get: { theme }, set: { chosen = $0 })) {
                ForEach(Theme.allCases, id: \.self) { Text($0.label) }
            }
            // The pages of a PDF are as they are.
            if book.kind != "pdf" {
                Picker("글꼴", selection: $serif) {
                    Text("고딕").tag(false)
                    Text("명조").tag(true)
                }
                Stepper("글자 크기 \(Int(size))", value: $size, in: 14...30, step: 1)
            }
        }
        .pickerStyle(.segmented)
        .padding(24)
        .presentationDetents([.height(book.kind == "pdf" ? 110 : 210)])
        .presentationDragIndicator(.visible)
    }
}

private struct BarButton: ViewModifier {
    func body(content: Content) -> some View {
        content.labelStyle(.iconOnly).frame(width: 44, height: 44).contentShape(.rect)
    }
}
