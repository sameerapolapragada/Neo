import Foundation
import Observation

enum PetInventoryPhase: Equatable {
    case loading
    case loaded
    case failed
}

@MainActor
@Observable
final class PetLibrary {
    private let repository: any PetRepository
    private let selection: any ActivePetStoring
    private let defaults: UserDefaults
    let ownerId: UUID

    private(set) var pets: [Pet] = []
    private(set) var activePetId: UUID?
    private(set) var phase: PetInventoryPhase = .loading
    var loadError: String?
    /// Set after the first pet is created, until the welcome confirmation is dismissed.
    var showingFirstPetWelcome = false
    /// One-time creation event. It is not stored and is cleared after the toast finishes.
    private(set) var creationToast: PetCreationToast?
    private var refreshGeneration = 0

    var isLoading: Bool { phase == .loading }

    init(
        ownerId: UUID,
        repository: any PetRepository,
        selection: any ActivePetStoring,
        defaults: UserDefaults = .standard
    ) {
        self.ownerId = ownerId
        self.repository = repository
        self.selection = selection
        self.defaults = defaults
        self.activePetId = selection.activePetId(for: ownerId)
    }

    var activePet: Pet? {
        if let activePetId, let pet = pets.first(where: { $0.id == activePetId }) {
            return pet
        }
        return pets.first
    }

    func refresh() async {
        refreshGeneration += 1
        let generation = refreshGeneration
        if pets.isEmpty {
            phase = .loading
            loadError = nil
        }
        do {
            let listed = try await repository.list(ownerId: ownerId)
            guard generation == refreshGeneration else { return }
            pets = listed
            restoreSelection()
            loadError = nil
            phase = .loaded
            if !pets.isEmpty && !showingFirstPetWelcome {
                OnboardingCompletion.markComplete(for: ownerId, defaults: defaults)
            }
        } catch {
            guard generation == refreshGeneration else { return }
            loadError = error.localizedDescription
            if pets.isEmpty {
                phase = .failed
            }
        }
    }

    func select(_ pet: Pet) {
        guard pet.ownerId == ownerId else { return }
        activePetId = pet.id
        selection.setActivePetId(pet.id, for: ownerId)
    }

    func noteDeleted(_ id: UUID) {
        pets.removeAll { $0.id == id }
        if activePetId == id {
            restoreSelection()
        }
        if pets.isEmpty {
            phase = .loaded
            loadError = nil
            showingFirstPetWelcome = false
        }
    }

    func noteSaved(_ pet: Pet, created: Bool = false) {
        guard pet.ownerId == ownerId else { return }
        let wasEmpty = pets.isEmpty
        if let index = pets.firstIndex(where: { $0.id == pet.id }) {
            pets[index] = pet
        } else {
            pets.insert(pet, at: 0)
        }
        phase = .loaded
        loadError = nil
        select(pet)
        guard created else { return }
        if wasEmpty && !OnboardingCompletion.isComplete(for: ownerId, defaults: defaults) {
            OnboardingCompletion.markComplete(for: ownerId, defaults: defaults)
        }
        creationToast = PetCreationToast(petName: pet.name)
    }

    func finishFirstPetWelcome() {
        OnboardingCompletion.markComplete(for: ownerId, defaults: defaults)
        showingFirstPetWelcome = false
    }

    func dismissCreationToast(matching id: UUID? = nil) {
        if let id, creationToast?.id != id { return }
        creationToast = nil
    }

    var route: AuthenticatedRoute {
        AuthenticatedRouter.route(
            phase: phase,
            petCount: pets.count,
            onboardingComplete: OnboardingCompletion.isComplete(for: ownerId, defaults: defaults),
            showingFirstPetWelcome: showingFirstPetWelcome
        )
    }

    private func restoreSelection() {
        if let activePetId, pets.contains(where: { $0.id == activePetId }) {
            return
        }
        if let first = pets.first {
            select(first)
        } else {
            activePetId = nil
            selection.setActivePetId(nil, for: ownerId)
        }
    }
}
