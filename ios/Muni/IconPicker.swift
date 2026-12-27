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
            }
        }
        .padding(24)
        .presentationDetents([.height(170)])
        .presentationDragIndicator(.visible)
    }

    private func choose(_ icon: AppIcon) {
        guard icon != current else { return }
        UIApplication.shared.setAlternateIconName(icon.name) { _ in
            // What it is now, also if iOS did not change it.
            DispatchQueue.main.async { current = .current }
        }
    }
}
