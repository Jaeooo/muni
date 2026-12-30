import SwiftUI

// The parts that the screens share. ios/DESIGN.md says how they are used.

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
        case .sepia: Color(hex: 0xf8f1e3)
        case .dark: Color(hex: 0x121212)
        }
    }

    var ink: Color {
        switch self {
        case .light: Color(hex: 0x171717)
        case .sepia: Color(hex: 0x2b2620)
        case .dark: Color(hex: 0xdedede)
        }
    }

    /// For small letters that come second.
    var muted: Color {
        switch self {
        case .light: Color(hex: 0x757575)
        case .sepia: Color(hex: 0x766d5e)
        case .dark: Color(hex: 0x8a8a8a)
        }
    }

    var line: Color {
        switch self {
        case .light: Color(hex: 0xd9d9d7)
        case .sepia: Color(hex: 0xdccfb6)
        case .dark: Color(hex: 0x3a3a3a)
        }
    }

    /// A cover without a picture.
    var cover: Color { self == .dark ? Color(hex: 0x1c1c1c) : Color(hex: 0xf4f4f3) }

    var scheme: ColorScheme { self == .dark ? .dark : .light }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255,
            blue: Double(hex & 255) / 255)
    }
}

extension Font {
    /// Noto Serif KR, since iOS has no Korean serif of its own. It grows with the phone's text size.
    static func serif(_ size: Double, bold: Bool = false) -> Font {
        .custom(bold ? "NotoSerifKR-SemiBold" : "NotoSerifKR-Regular", size: size)
    }
}

/// An iPad, and not a phone held sideways.
func isLarge(_ screen: CGSize) -> Bool { screen.width >= 700 && screen.height >= 700 }

/// The space beside the text on a screen of this size: `--side` of ios/web/reader.css.
func readingMargin(_ screen: CGSize) -> Double {
    guard isLarge(screen) else { return 28 }
    return max(screen.width / 10, (screen.width - 880) / 2)
}

/// The app's own icons: thin lines in a square of 24.
enum Icon: Shape {
    case back, contents, plus

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for line in lines { path.addLines(line.map { CGPoint(x: $0.0, y: $0.1) }) }
        return path.applying(.init(scaleX: rect.width / 24, y: rect.height / 24))
    }

    private var lines: [[(Double, Double)]] {
        switch self {
        case .back: [[(15, 4), (7, 12), (15, 20)]]
        case .contents: [[(3, 6), (21, 6)], [(3, 12), (21, 12)], [(3, 18), (15, 18)]]
        case .plus: [[(12, 2), (12, 22)], [(2, 12), (22, 12)]]
        }
    }
}

/// The movements of the app, so that alike things take alike time.
enum Motion {
    /// The controls come and go.
    static let fade = Animation.easeOut(duration: 0.15)
    /// A panel, or the covers making room. It does not overshoot: a panel would leave the edge.
    static let move = Animation.spring(duration: 0.32, bounce: 0)
}

/// How everything that can be tapped answers a finger: at once when it comes down, with a spring
/// when it is lifted.
struct Press: ButtonStyle {
    var scale = 1.0
    var opacity = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let icon = Press(scale: 0.84, opacity: 0.5)
    static let tile = Press(scale: 0.95)
    static let row = Press(opacity: 0.4)

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .scaleEffect(pressed && !reduceMotion ? scale : 1)
            // Without the movement something else has to show the touch.
            .opacity(pressed ? (reduceMotion ? min(opacity, 0.6) : opacity) : 1)
            .animation(pressed ? .easeOut(duration: 0.08) : .spring(duration: 0.35, bounce: 0.4), value: pressed)
    }
}

struct IconButton: View {
    let icon: Icon
    let label: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            icon.stroke(lineWidth: 1.4).frame(width: 24, height: 24)
                .frame(width: 44, height: 44).contentShape(.rect)
        }
        .buttonStyle(Press.icon)
        .accessibilityLabel(label)
    }
}

/// The open book of the app icon (ios/icon.cjs) as one line.
private struct BookOutline: Shape {
    func path(in rect: CGRect) -> Path {
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        var path = Path()
        path.move(to: at(512, 330))
        path.addCurve(to: at(186, 258), control1: at(431, 262), control2: at(298, 240))
        path.addQuadCurve(to: at(150, 300), control: at(150, 264))
        path.addLine(to: at(150, 700))
        path.addQuadCurve(to: at(188, 731), control: at(150, 736))
        path.addCurve(to: at(512, 800), control1: at(309, 716), control2: at(425, 740))
        path.addCurve(to: at(836, 731), control1: at(599, 740), control2: at(715, 716))
        path.addQuadCurve(to: at(874, 700), control: at(874, 736))
        path.addLine(to: at(874, 300))
        path.addQuadCurve(to: at(838, 258), control: at(874, 264))
        path.addCurve(to: at(512, 330), control1: at(726, 240), control2: at(593, 262))
        path.addLine(to: at(512, 800))
        let scale = rect.width / 744
        return path.applying(.init(translationX: -140, y: -240)).applying(.init(scaleX: scale, y: scale))
    }
}

/// What a screen without anything on it says.
struct Notice: View {
    let text: String
    let theme: Theme

    var body: some View {
        VStack(spacing: 20) {
            BookOutline()
                .stroke(theme.muted.opacity(0.75), style: .init(lineWidth: 1.4, lineJoin: .round))
                .frame(width: 84, height: 65)
                .accessibilityHidden(true)
            Text(text).font(.serif(17)).foregroundStyle(theme.muted).multilineTextAlignment(.center)
        }
        .padding(28)
        .contentShape(.rect)
    }
}

/// Something that is on or off. The box is that of a task list in a book (ios/web/muni.css).
struct CheckRow: View {
    let label: LocalizedStringKey
    let isOn: Bool
    let theme: Theme
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack {
                Text(label).font(.subheadline)
                Spacer(minLength: 16)
                Rectangle().strokeBorder(theme.ink, lineWidth: 1.4)
                    .overlay { if isOn { Rectangle().fill(theme.ink).frame(width: 9, height: 9) } }
                    .frame(width: 19, height: 19)
            }
            .frame(height: 44)
            .contentShape(.rect)
        }
        .buttonStyle(Press.row)
        .accessibilityRepresentation {
            Toggle(label, isOn: .init(get: { isOn }, set: { _ in toggle() }))
        }
    }
}

/// A line with a dot. The value is set when the dot is let go; `held` is where it is until then.
struct ThinSlider: View {
    let label: LocalizedStringKey
    let value: Double
    let range: ClosedRange<Double>
    let theme: Theme
    @Binding var held: Double?
    let set: (Double) -> Void
    @GestureState private var touched = false

    private var shown: Double { min(max(held ?? value, range.lowerBound), range.upperBound) }

    var body: some View {
        GeometryReader { room in
            let width = max(room.size.width, 1)
            let share = (shown - range.lowerBound) / (range.upperBound - range.lowerBound)
            ZStack(alignment: .leading) {
                Rectangle().fill(theme.line).frame(height: 1)
                Rectangle().fill(theme.ink).frame(width: width * share, height: 1)
                Circle().fill(theme.ink).frame(width: 11, height: 11)
                    .scaleEffect(touched ? 1.6 : 1)
                    .animation(.spring(duration: 0.3, bounce: 0.3), value: touched)
                    .offset(x: width * share - 5.5)
            }
            .frame(width: width, height: room.size.height)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($touched) { _, touched, _ in touched = true }
                    .onChanged { held = step(at: $0.location.x / width) }
                    .onEnded {
                        held = nil
                        set(step(at: $0.location.x / width))
                    })
        }
        // iOS may take the touch away, which ends nothing.
        .onChange(of: touched) { if !touched { held = nil } }
        .accessibilityRepresentation {
            Slider(value: .init(get: { shown }, set: { set($0.rounded()) }), in: range, step: 1) {
                Text(label)
            }
            .accessibilityValue("\(Int(shown))")
        }
    }

    private func step(at share: Double) -> Double {
        let share = min(max(share, 0), 1)
        return (range.lowerBound + share * (range.upperBound - range.lowerBound)).rounded()
    }
}

/// A sheet on the bottom edge. The one of iOS floats and has round corners.
struct Panel<Heading: View, Content: View>: View {
    let theme: Theme
    let side: Double
    let close: () -> Void
    /// The part that pulls the panel down. What scrolls must not be in it.
    @ViewBuilder let heading: Heading
    @ViewBuilder let content: Content
    @GestureState(resetTransaction: Transaction(animation: Motion.move)) private var pulled = 0.0

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(theme.line).frame(height: 1).ignoresSafeArea(edges: .horizontal)
            VStack(spacing: 0) {
                heading
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                    .gesture(
                        // Not in its own space, which moves with it.
                        DragGesture(coordinateSpace: .global)
                            .updating($pulled) { drag, pulled, _ in pulled = max(drag.translation.height, 0) }
                            .onEnded { if $0.predictedEndTranslation.height > 100 { close() } })
                content
            }
            .padding(.horizontal, side)
            .padding(.bottom, 10)
        }
        .background { theme.ground.ignoresSafeArea() }
        .offset(y: pulled)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
    }
}
