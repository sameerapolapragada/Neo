import SwiftUI

/// Keeps the existing iPhone layout, and centers that same layout on iPad instead of stretching it.
enum NeoLayout {
    /// Reading column used when the window is regular width: iPad portrait, iPad landscape, and wide split views.
    static let readableMaxWidth: CGFloat = 680

    static func contentWidth(proposed: CGFloat, isRegularWidth: Bool) -> CGFloat {
        guard isRegularWidth, proposed.isFinite, proposed > 0 else { return proposed }
        return min(proposed, readableMaxWidth)
    }
}

private struct NeoReadablePage: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    func body(content: Content) -> some View {
        let regular = horizontalSizeClass == .regular
        content
            .frame(
                maxWidth: regular ? NeoLayout.readableMaxWidth : .infinity,
                maxHeight: .infinity
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension View {
    /// On iPhone, and in a compact iPad split, this leaves the screen full width.
    /// On a regular-width iPad window, it centers the screen in a readable column.
    func neoReadablePage() -> some View {
        modifier(NeoReadablePage())
    }
}
