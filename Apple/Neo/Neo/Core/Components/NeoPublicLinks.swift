import SwiftUI

enum NeoPublicWeb {
    static let home = URL(string: "https://neochronicles.com/")!
    static let privacy = URL(string: "https://neochronicles.com/privacy/")!
    static let support = URL(string: "https://neochronicles.com/support/")!
}

struct NeoPublicLinks: View {
    var body: some View {
        HStack(spacing: NeoSpacing.lg) {
            Link("Privacy Policy", destination: NeoPublicWeb.privacy)
                .accessibilityLabel("Privacy Policy")
            Link("Support", destination: NeoPublicWeb.support)
                .accessibilityLabel("Support")
        }
        .font(NeoFont.callout.weight(.semibold))
        .foregroundStyle(NeoColor.espresso)
        .frame(maxWidth: .infinity, minHeight: NeoSpacing.minTapTarget, alignment: .leading)
    }
}
