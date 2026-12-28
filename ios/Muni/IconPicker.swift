import SwiftUI

/// The icons of ios/icons.cjs.
private enum AppIcon: String, CaseIterable {
    case mono = "AppIcon"
    case sunset = "AppIcon-Sunset"
    case ocean = "AppIcon-Ocean"
    case pattern = "AppIcon-Pattern"

    var label: String {
        switch self {
        case .mono: "무채색"
        case .sunset: "노을"
        case .ocean: "바다"
        case .pattern: "무늬"
        }
    }

    /// What iOS calls it: the first icon has no name.
    var name: String? { self == .mono ? nil : rawValue }

    static var current: AppIcon {
        allCases.first { $0.name == UIApplication.shared.alternateIconName } ?? .mono
    }
}

struct IconPicker: View {
    @State private var current = AppIcon.current
    @State private var failed = false
    #if DEBUG
    /// What iOS said about each change, for the UI test.
    @State private var check = ""
    #endif

    var body: some View {
        HStack(spacing: 16) {
            ForEach(AppIcon.allCases, id: \.self) { icon in
                Button { choose(icon) } label: {
                    VStack(spacing: 8) {
                        Image("\(icon.rawValue)-Picture").resizable().scaledToFit()
                            .clipShape(.rect(cornerRadius: 14))
                            .padding(4)
                            .overlay {
                                RoundedRectangle(cornerRadius: 18)
                                    .stroke(.primary.opacity(icon == current ? 1 : 0.12), lineWidth: icon == current ? 2 : 0.5)
                            }
                        Text(icon.label).font(.footnote)
                    }
                    .frame(maxWidth: 80)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(icon.label)
                .accessibilityAddTraits(icon == current ? .isSelected : [])
                #if DEBUG
                .accessibilityValue(check)
                #endif
            }
        }
        .padding(24)
        .presentationDetents([.height(140)])
        .presentationDragIndicator(.visible)
        .alert("아이콘을 바꾸지 못했어요", isPresented: $failed) {} message: { Text("잠시 뒤에 다시 눌러 주세요.") }
    }

    private func choose(_ icon: AppIcon) {
        guard icon != current else { return }
        UIApplication.shared.setAlternateIconName(icon.name) { error in
            DispatchQueue.main.async {
                current = .current
                // iOS 26 may report an error although it changed the icon.
                failed = current != icon
                #if DEBUG
                check += "\(icon.label): \(error.map { "\($0 as NSError)" } ?? "no error"). "
                #endif
            }
        }
    }
}
