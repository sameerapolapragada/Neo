import SwiftUI

struct AuthenticatedExperience: View {
    var app: AppModel
    var library: PetLibrary
    var dependencies: AppDependencies

    var body: some View {
        ZStack {
            destination
        }
        .overlay(alignment: .top) {
            if let toast = library.creationToast {
                PetCreationToastBanner(toast: toast) {
                    library.dismissCreationToast(matching: toast.id)
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: library.creationToast?.id)
        .task(id: library.creationToast?.id) {
            guard let toast = library.creationToast else { return }
            try? await Task.sleep(for: .seconds(PetCreationToastTiming.visibleSeconds))
            guard !Task.isCancelled else { return }
            library.dismissCreationToast(matching: toast.id)
        }
    }

    @ViewBuilder
    private var destination: some View {
        switch library.route {
        case .loadingPets:
            ProgressView("Loading your pets")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(NeoColor.homeBackground.ignoresSafeArea())
                .accessibilityIdentifier("loadingPets")
        case .petLoadFailed:
            PetLoadFailureView(message: library.loadError ?? "We couldn't reach your pets. Check your connection and try again.") {
                Task { await library.refresh() }
            }
        case .onboarding:
            OnboardingView(library: library, editing: dependencies.editing)
        case .addPet:
            ReturningPetStartView(library: library, editing: dependencies.editing)
        case .firstPetWelcome:
            FirstPetWelcomeView(name: library.activePet?.name ?? "your pet") {
                library.finishFirstPetWelcome()
            }
        case .home:
            MainTabView(app: app, library: library, dependencies: dependencies)
        }
    }
}
