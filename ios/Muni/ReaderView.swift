import Observation
import SwiftUI

enum Theme: String, CaseIterable {
    case light, sepia, dark

    var label: LocalizedStringKey {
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
    /// To a page, counted from 0.
    @ObservationIgnored var jump: (Int) -> Void = { _ in }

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
    /// Whether the phone is dark. The view's own scheme is that of the theme, and stays so.
    let phone: ColorScheme
    @State private var reader = Reader()
    @State private var showsContents = false
    @State private var showsStyle = false
    /// Where the slider is held; the page turns when it is let go.
    @State private var held: Double?
    @AppStorage("size") private var size = 18.0
    @AppStorage("serif") private var serif = false
    @AppStorage("theme") private var chosen: Theme?
    @Environment(\.dismiss) private var dismiss

    private var theme: Theme { chosen ?? (phone == .dark ? .dark : .light) }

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
            if reader.pages > 0 { pages }
        }
        // Always, so that the room for the page does not change with the controls.
        .statusBarHidden()
        .persistentSystemOverlays(reader.controls ? .automatic : .hidden)
        .tint(.primary)
        .sheet(isPresented: $showsContents) { contents }
        .sheet(isPresented: $showsStyle) { styles }
        .preferredColorScheme(theme.scheme)
        .onAppear { shelf.opened(book) }
    }

    /// As high as the room that ios/web/reader.css leaves below the text.
    private var pages: some View {
        HStack(spacing: 16) {
            if reader.controls && reader.pages > 1 {
                Slider(
                    value: .init(get: { held ?? Double(reader.page) }, set: slide),
                    in: 0...Double(reader.pages - 1)
                ) {
                    Text("쪽")
                } onEditingChanged: { holds in
                    let last = held
                    held = holds ? Double(reader.page) : nil
                    if !holds, let last { reader.jump(Int(last.rounded())) }
                }
                .accessibilityValue("\(reader.page + 1)")
            }
            Text("\(Int((held ?? Double(reader.page)).rounded()) + 1) / \(reader.pages)")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("page")
                #if DEBUG
                .accessibilityValue(reader.check)
                #endif
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity)
        .frame(height: 44)
        .background { if reader.controls { theme.ground.ignoresSafeArea(edges: .bottom) } }
        .allowsHitTesting(reader.controls)
    }

    /// A value may still come after the slider was let go, and VoiceOver never holds it.
    private func slide(to page: Double) {
        if held == nil { reader.jump(Int(page.rounded())) } else { held = page }
    }

    private var bar: some View {
        HStack(spacing: 4) {
            Button("닫기", systemImage: "chevron.left") { dismiss() }.modifier(BarButton())
            Text(book.title).font(.subheadline.weight(.medium)).lineLimit(1)
                .frame(maxWidth: .infinity)
            if !reader.contents.isEmpty {
                Button("목차", systemImage: "list.bullet") { showsContents = true }.modifier(BarButton())
            }
            if reader.problem == nil {
                Button("보기", systemImage: "textformat.size") { showsStyle = true }.modifier(BarButton())
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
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
                .listRowBackground(theme.ground)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .navigationTitle("목차")
            .navigationBarTitleDisplayMode(.inline)
        }
        .tint(.primary)
        // A sheet does not follow the view that it came from.
        .preferredColorScheme(theme.scheme)
        .presentationDetents([.medium, .large])
        .presentationBackground(theme.ground)
        .presentationDragIndicator(.visible)
    }

    private var styles: some View {
        VStack(spacing: 20) {
            Picker("테마", selection: $chosen) {
                // As the phone is.
                Text("자동").tag(Theme?.none)
                ForEach(Theme.allCases, id: \.self) { Text($0.label).tag(Theme?.some($0)) }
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
        .preferredColorScheme(theme.scheme)
        .presentationDetents([.height(book.kind == "pdf" ? 110 : 210)])
        .presentationBackground(theme.ground)
        .presentationDragIndicator(.visible)
    }
}

private struct BarButton: ViewModifier {
    func body(content: Content) -> some View {
        content.labelStyle(.iconOnly).frame(width: 44, height: 44).contentShape(.rect)
    }
}
