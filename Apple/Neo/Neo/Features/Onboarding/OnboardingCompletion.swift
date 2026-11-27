import Foundation

struct PetCreationToast: Equatable, Identifiable {
    let id: UUID
    var petName: String

    init(id: UUID = UUID(), petName: String) {
        self.id = id
        self.petName = petName
    }

    var title: String { "\(petName) is ready!" }
    var detail: String { "Your pet profile has been created." }
}

enum PetCreationToastTiming {
    static let visibleSeconds: Double = 3
}

enum OnboardingCompletion {
    static func isComplete(for ownerId: UUID, defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: key(ownerId))
    }

    static func markComplete(for ownerId: UUID, defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: key(ownerId))
    }

    static func key(_ ownerId: UUID) -> String {
        "neo.onboarding.completed.\(ownerId.uuidString)"
    }
}

enum AuthenticatedRoute: Equatable {
    case loadingPets
    case petLoadFailed
    case onboarding
    case addPet
    case firstPetWelcome
    case home
}

enum AuthenticatedRouter {
    static func route(
        phase: PetInventoryPhase,
        petCount: Int,
        onboardingComplete: Bool,
        showingFirstPetWelcome: Bool
    ) -> AuthenticatedRoute {
        if showingFirstPetWelcome {
            return .firstPetWelcome
        }
        if petCount == 0 {
            switch phase {
            case .loading:
                return .loadingPets
            case .failed:
                return .petLoadFailed
            case .loaded:
                return onboardingComplete ? .addPet : .onboarding
            }
        }
        return .home
    }
}

enum PetSwitcherAccess {
    static func opensMenu(canSwitch: Bool, petCount: Int) -> Bool {
        canSwitch && petCount > 0
    }

    static func detail(breed: String, species: String) -> String {
        let trimmed = breed.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return species
        }
        return trimmed
    }
}
