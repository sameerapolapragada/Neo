import SwiftUI

enum NeoPublicWeb {
    static let home = URL(string: "https://neochronicles.com/")!
    static let privacy = URL(string: "https://neochronicles.com/privacy/")!
    static let support = URL(string: "https://neochronicles.com/support/")!
}

struct NeoPublicLinks: View {
    var placement: Placement = .leading

    enum Placement {
        /// Sits with other leading form rows, as on Account and an empty profile.
        case leading
        /// Quiet centered footer for the sign-in screen.
        case centered
    }

    var body: some View {
        switch placement {
        case .leading:
            HStack(spacing: NeoSpacing.lg) {
                policy
                support
            }
            .font(NeoFont.callout.weight(.semibold))
            .foregroundStyle(NeoColor.espresso)
            .tint(NeoColor.espresso)
            .frame(maxWidth: .infinity, minHeight: NeoSpacing.minTapTarget, alignment: .leading)
        case .centered:
            VStack(spacing: NeoSpacing.md) {
                Capsule()
                    .fill(NeoColor.subtleBeige)
                    .frame(width: 36, height: 2)
                    .accessibilityHidden(true)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: NeoSpacing.sm) {
                        policy
                        Text("·")
                            .foregroundStyle(NeoColor.caramel)
                            .accessibilityHidden(true)
                        support
                    }
                    VStack(spacing: 0) {
                        policy
                        support
                    }
                }
            }
            .font(NeoFont.caption.weight(.semibold))
            .foregroundStyle(NeoColor.warmBrown)
            .tint(NeoColor.warmBrown)
            .frame(maxWidth: .infinity)
            .padding(.top, NeoSpacing.sm)
        }
    }

    private var policy: some View {
        Link("Privacy Policy", destination: NeoPublicWeb.privacy)
            .accessibilityLabel("Privacy Policy")
            .frame(minHeight: NeoSpacing.minTapTarget)
    }

    private var support: some View {
        Link("Support", destination: NeoPublicWeb.support)
            .accessibilityLabel("Support")
            .frame(minHeight: NeoSpacing.minTapTarget)
    }
}
