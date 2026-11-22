import SwiftUI

extension NeoSection {
    var title: String {
        switch self {
        case .home: "Home"
        case .moments: "Moments"
        case .timeline: "Timeline"
        case .profile: "Profile"
        }
    }

    var symbol: String {
        switch self {
        case .home: "house.fill"
        case .moments: "photo.on.rectangle"
        case .timeline: "clock"
        case .profile: "pawprint.fill"
        }
    }

    static let barOrder: [NeoSection] = [.home, .moments, .timeline, .profile]
}

struct NeoFloatingTabBar: View {
    @Binding var selection: NeoSection

    var body: some View {
        HStack(spacing: 4) {
            ForEach(NeoSection.barOrder, id: \.self) { section in
                tab(section)
            }
        }
        .padding(6)
        .background(NeoColor.white)
        .clipShape(Capsule(style: .continuous))
        .overlay(
            Capsule(style: .continuous)
                .stroke(NeoColor.homeBorder, lineWidth: 1)
        )
        .shadow(color: NeoColor.espresso.opacity(0.08), radius: 14, y: 6)
        .accessibilityElement(children: .contain)
    }

    private func tab(_ section: NeoSection) -> some View {
        let selected = selection == section
        return Button {
            self.selection = section
        } label: {
            VStack(spacing: 3) {
                Image(systemName: section.symbol)
                    .font(.body.weight(.semibold))
                Text(section.title)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(selected ? NeoColor.espresso : NeoColor.black.opacity(0.72))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(selected ? NeoColor.peach : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(section.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension View {
    /// Pins the floating tab bar to this root screen. Pushed screens omit it.
    func neoTabBar(_ selection: Binding<NeoSection>?) -> some View {
        safeAreaInset(edge: .bottom, spacing: 10) {
            if let selection {
                NeoFloatingTabBar(selection: selection)
                    .padding(.horizontal, 18)
            }
        }
    }
}
