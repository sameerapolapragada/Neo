import SwiftUI

struct MomentBrowse: Hashable {
    var category: MomentCategory?
    var tag: MomentTag?
    var favoritesOnly: Bool
    var title: String
}

struct MomentSuggestion: Identifiable, Equatable {
    var id: String
    var title: String
    var symbol: String
    var fill: Color
    var prefill: MomentDraftPrefill
}

enum MomentSuggestions {
    static let featured: [MomentSuggestion] = [
        MomentSuggestion(
            id: "mealtime",
            title: "Mealtime Moments",
            symbol: "fork.knife",
            fill: NeoColor.peach,
            prefill: MomentDraftPrefill(
                title: "Mealtime Moments",
                category: .daily,
                promptId: "suggestion.mealtime",
                tag: .eating
            )
        ),
        MomentSuggestion(
            id: "outdoor",
            title: "Outdoor Adventure",
            symbol: "mountain.2",
            fill: NeoColor.sage,
            prefill: MomentDraftPrefill(
                title: "Outdoor Adventure",
                category: .adventure,
                promptId: "suggestion.outdoor",
                tag: .exploring
            )
        ),
        MomentSuggestion(
            id: "routine",
            title: "A Sweet Daily Routine",
            symbol: "heart",
            fill: NeoColor.homeBackground,
            prefill: MomentDraftPrefill(
                title: "A Sweet Daily Routine",
                category: .daily,
                promptId: "suggestion.routine",
                tag: nil
            )
        )
    ]
}

struct MomentTagChip: View {
    var title: String
    var symbol: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.caption.weight(.semibold))
                Text(title)
                    .font(NeoFont.caption.weight(.semibold))
            }
            .foregroundStyle(NeoColor.espresso)
            .padding(.horizontal, NeoSpacing.md)
            .frame(minHeight: 40)
            .background(NeoColor.white)
            .clipShape(Capsule())
            .shadow(color: NeoColor.espresso.opacity(0.06), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

struct MomentSuggestionsSection: View {
    var onSelect: (MomentSuggestion) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: NeoSpacing.md) {
            HStack(spacing: NeoSpacing.sm) {
                Text("Moment Suggestions")
                    .font(NeoFont.sectionTitle)
                    .foregroundStyle(NeoColor.espresso)
                Image(systemName: "sparkles")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(NeoColor.caramel)
                    .accessibilityHidden(true)
            }
            Text("Need an idea? Capture a moment like these.")
                .font(NeoFont.callout)
                .foregroundStyle(NeoColor.warmBrown)
                .fixedSize(horizontal: false, vertical: true)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: NeoSpacing.sm) {
                    ForEach(MomentSuggestions.featured) { suggestion in
                        MomentSuggestionCard(suggestion: suggestion) {
                            onSelect(suggestion)
                        }
                    }
                }
            }
        }
        .padding(NeoSpacing.md)
        .background(NeoColor.white)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(NeoColor.homeBorder, lineWidth: 1)
        )
        .shadow(color: NeoColor.espresso.opacity(0.05), radius: 8, y: 3)
    }
}

struct MomentSuggestionCard: View {
    var suggestion: MomentSuggestion
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: NeoSpacing.sm) {
                Image(systemName: suggestion.symbol)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(NeoColor.espresso)
                    .frame(width: 36, height: 36)
                    .background(NeoColor.white.opacity(0.7))
                    .clipShape(Circle())
                Text(suggestion.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NeoColor.espresso)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: 148, alignment: .topLeading)
            .frame(minHeight: 128, alignment: .topLeading)
            .padding(NeoSpacing.md)
            .background(suggestion.fill)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Suggestion, \(suggestion.title)")
        .accessibilityHint("Opens a new moment with this idea. Nothing is saved until you save it.")
    }
}

struct LatestMomentCard: View {
    var moment: PetMoment
    var imageURL: URL?
    var onOpen: () -> Void
    var onToggleFavorite: () -> Void
    var onEdit: () -> Void
    var onShare: () -> Void
    var onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: NeoSpacing.sm) {
            ZStack(alignment: .topTrailing) {
                Button(action: onOpen) {
                    FeedCoverImage(url: imageURL, path: moment.coverPath, roundsCorners: false)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open \(moment.title)")
                HStack(spacing: NeoSpacing.xs) {
                    Button(action: onToggleFavorite) {
                        Image(systemName: moment.isFavorite ? "heart.fill" : "heart")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(NeoColor.espresso)
                            .frame(width: NeoSpacing.minTapTarget, height: NeoSpacing.minTapTarget)
                            .background(NeoColor.white.opacity(0.92))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(moment.isFavorite ? "Unfavorite \(moment.title)" : "Favorite \(moment.title)")
                    Menu {
                        Button("Edit Moment", action: onEdit)
                        Button("Share Moment", action: onShare)
                        Button("Delete Moment", role: .destructive, action: onDelete)
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(NeoColor.espresso)
                            .frame(width: NeoSpacing.minTapTarget, height: NeoSpacing.minTapTarget)
                            .background(NeoColor.white.opacity(0.92))
                            .clipShape(Circle())
                    }
                    .accessibilityLabel("More actions for \(moment.title)")
                }
                .padding(NeoSpacing.sm)
            }
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: NeoSpacing.xs) {
                    Text(moment.title)
                        .font(NeoFont.cardTitle)
                        .foregroundStyle(NeoColor.espresso)
                        .multilineTextAlignment(.leading)
                    if !moment.caption.isEmpty {
                        Text(moment.caption)
                            .font(NeoFont.callout)
                            .foregroundStyle(NeoColor.warmBrown)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                    HStack(spacing: NeoSpacing.sm) {
                        Text(moment.category.rawValue)
                            .font(NeoFont.caption.weight(.semibold))
                            .foregroundStyle(NeoColor.espresso)
                            .padding(.horizontal, NeoSpacing.sm)
                            .padding(.vertical, NeoSpacing.xs)
                            .background(NeoColor.peach)
                            .clipShape(Capsule())
                        Text(moment.dateLabel())
                            .font(NeoFont.caption)
                            .foregroundStyle(NeoColor.warmBrown)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, NeoSpacing.md)
            .padding(.bottom, NeoSpacing.md)
        }
        .background(NeoColor.white)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(NeoColor.homeBorder, lineWidth: 1)
        )
        .shadow(color: NeoColor.espresso.opacity(0.05), radius: 8, y: 3)
    }
}

struct MomentsEmptyState: View {
    var title: String
    var message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: NeoSpacing.md) {
            Text(title)
                .font(NeoFont.cardTitle)
                .foregroundStyle(NeoColor.espresso)
            Text(message)
                .font(NeoFont.callout)
                .foregroundStyle(NeoColor.warmBrown)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(NeoPrimaryButtonStyle())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(NeoSpacing.md)
        .background(NeoColor.white)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(NeoColor.homeBorder, lineWidth: 1)
        )
    }
}

struct MomentTagDirectoryView: View {
    var petName: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NeoSpacing.lg) {
                directoryGroup("Categories") {
                    tagLink("Daily", symbol: "sun.max", browse: MomentBrowse(category: .daily, tag: nil, favoritesOnly: false, title: "Daily"))
                    tagLink("Adventure", symbol: "map", browse: MomentBrowse(category: .adventure, tag: nil, favoritesOnly: false, title: "Adventure"))
                    tagLink("Milestone", symbol: "star", browse: MomentBrowse(category: .milestone, tag: nil, favoritesOnly: false, title: "Milestone"))
                }
                directoryGroup("Favorites") {
                    tagLink("Favorite", symbol: "heart", browse: MomentBrowse(category: nil, tag: nil, favoritesOnly: true, title: "Favorite"))
                }
                directoryGroup("Tags") {
                    ForEach(MomentTag.allCases) { tag in
                        tagLink(tag.title, symbol: "tag", browse: MomentBrowse(category: nil, tag: tag, favoritesOnly: false, title: tag.title))
                    }
                }
            }
            .padding(NeoSpacing.screenMargin)
        }
        .background(NeoColor.homeBackground.ignoresSafeArea())
        .navigationTitle("\(petName)'s Tags")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func directoryGroup<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: NeoSpacing.sm) {
            Text(title)
                .font(NeoFont.sectionTitle)
                .foregroundStyle(NeoColor.espresso)
            content()
        }
    }

    private func tagLink(_ title: String, symbol: String, browse: MomentBrowse) -> some View {
        NavigationLink(value: MomentRoute.collection(browse)) {
            HStack(spacing: NeoSpacing.sm) {
                Image(systemName: symbol)
                    .foregroundStyle(NeoColor.espresso)
                    .frame(width: 24)
                Text(title)
                    .font(NeoFont.body)
                    .foregroundStyle(NeoColor.espresso)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(NeoColor.caramel)
            }
            .padding(NeoSpacing.md)
            .frame(maxWidth: .infinity, minHeight: NeoSpacing.minTapTarget, alignment: .leading)
            .background(NeoColor.white)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(NeoColor.homeBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}
