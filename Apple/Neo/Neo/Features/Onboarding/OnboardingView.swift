import SwiftUI

struct OnboardingView: View {
    var library: PetLibrary
    var editing: ProfileEditingDependencies
    @State private var page = 0

    var body: some View {
        ZStack {
            if page == 0 {
                welcome
            } else if page == 1 {
                features
            }
            // Stays mounted so Back can return to the previous page without dropping the draft.
            createPet
                .opacity(page == 2 ? 1 : 0)
                .allowsHitTesting(page == 2)
                .accessibilityHidden(page != 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(NeoColor.homeBackground.ignoresSafeArea())
    }

    private var welcome: some View {
        ScreenScaffold {
            NeoLogoMark(maxWidth: 220)
                .frame(maxWidth: .infinity)
            Text("Welcome to Neo Chronicles")
                .fixedSize(horizontal: false, vertical: true)
                .font(NeoFont.displayName)
                .foregroundStyle(NeoColor.espresso)
                .accessibilityIdentifier("onboardingWelcome")
            Text("A scrapbook for the life you share. We'll start by adding the pet you want to remember.")
                .font(NeoFont.body)
                .foregroundStyle(NeoColor.warmBrown)
                .fixedSize(horizontal: false, vertical: true)
            Button("Continue") { page = 1 }
                .buttonStyle(NeoPrimaryButtonStyle())
                .accessibilityIdentifier("onboardingContinue")
        }
    }

    private var features: some View {
        ScreenScaffold {
            Text("Moments and Paw Check")
                .font(NeoFont.displayName)
                .foregroundStyle(NeoColor.espresso)
                .accessibilityIdentifier("onboardingFeatures")
            Text("Two ways to keep their story, once their profile exists.")
                .font(NeoFont.body)
                .foregroundStyle(NeoColor.warmBrown)
                .fixedSize(horizontal: false, vertical: true)
            featureCard(
                symbol: "photo",
                title: "Moments",
                message: "Save a photo and a few words from an ordinary day, an adventure, or a milestone.",
                fill: NeoColor.white
            )
            featureCard(
                symbol: "heart.text.square",
                title: "Paw Check",
                message: "A short check-in for appetite, energy, and anything that seems unusual.",
                fill: NeoColor.sage
            )
            Button("Continue") { page = 2 }
                .buttonStyle(NeoPrimaryButtonStyle())
            Button("Back") { page = 0 }
                .buttonStyle(NeoQuietButtonStyle())
        }
    }

    private var createPet: some View {
        EditPetProfileView(
            ownerId: library.ownerId,
            pet: nil,
            editing: editing,
            library: library,
            onCancel: { page = 1 }
        )
    }

    private func featureCard(symbol: String, title: String, message: String, fill: Color) -> some View {
        HStack(alignment: .top, spacing: NeoSpacing.md) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(NeoColor.espresso)
                .frame(width: NeoSpacing.minTapTarget, height: NeoSpacing.minTapTarget)
                .background(NeoColor.peach)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: NeoSpacing.xs) {
                Text(title)
                    .font(NeoFont.cardTitle)
                    .foregroundStyle(NeoColor.espresso)
                Text(message)
                    .font(NeoFont.callout)
                    .foregroundStyle(NeoColor.warmBrown)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(NeoSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill)
        .clipShape(RoundedRectangle(cornerRadius: NeoSpacing.cardRadius, style: .continuous))
    }
}

struct FirstPetWelcomeView: View {
    var name: String
    var onContinue: () -> Void

    var body: some View {
        ScreenScaffold {
            NeoLogoMark(maxWidth: 200)
                .frame(maxWidth: .infinity)
            Text("Welcome, \(name)!")
                .font(NeoFont.displayName)
                .foregroundStyle(NeoColor.espresso)
                .accessibilityIdentifier("firstPetWelcome")
            Text("\(name)'s profile is ready. Start capturing your life together.")
                .font(NeoFont.body)
                .foregroundStyle(NeoColor.warmBrown)
                .fixedSize(horizontal: false, vertical: true)
            Button("Continue", action: onContinue)
                .buttonStyle(NeoPrimaryButtonStyle())
                .accessibilityIdentifier("firstPetContinue")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(NeoColor.homeBackground.ignoresSafeArea())
    }
}

struct ReturningPetStartView: View {
    var library: PetLibrary
    var editing: ProfileEditingDependencies

    var body: some View {
        NavigationStack {
            ScreenScaffold {
                NeoLogoMark(maxWidth: 200)
                    .frame(maxWidth: .infinity)
                Text("Add your pet")
                    .font(NeoFont.displayName)
                    .foregroundStyle(NeoColor.espresso)
                Text("This account doesn't have a pet profile yet. Add one to open Home.")
                    .font(NeoFont.body)
                    .foregroundStyle(NeoColor.warmBrown)
                    .fixedSize(horizontal: false, vertical: true)
                NavigationLink {
                    EditPetProfileView(
                        ownerId: library.ownerId,
                        pet: nil,
                        editing: editing,
                        library: library
                    )
                } label: {
                    Text("Add Your Pet")
                }
                .buttonStyle(NeoPrimaryButtonStyle())
                .accessibilityIdentifier("returningAddPet")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(NeoColor.homeBackground.ignoresSafeArea())
        }
    }
}

struct PetLoadFailureView: View {
    var message: String
    var retry: () -> Void

    var body: some View {
        ScreenScaffold {
            EmptyStateView(
                title: "Pets couldn't be loaded",
                message: message,
                systemImage: "wifi.exclamationmark"
            )
            Button("Retry", action: retry)
                .buttonStyle(NeoPrimaryButtonStyle())
                .accessibilityIdentifier("retryPetLoad")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(NeoColor.homeBackground.ignoresSafeArea())
        .accessibilityIdentifier("petLoadError")
    }
}
