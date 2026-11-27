import XCTest
@testable import Neo

@MainActor
final class AuthOnboardingRoutingTests: XCTestCase {
    func testSignupWithSessionEntersTheAppWithoutConfirmation() async {
        let owner = UUID()
        let auth = ScriptedAuth()
        auth.signUpResult = SignUpResult(ownerId: owner, needsEmailConfirmation: false)
        let app = makeApp(auth: auth, pets: InMemoryPetRepository())

        await app.submitAuth(email: "ada@example.com", password: "correct-horse", creatingAccount: true)

        XCTAssertEqual(app.gate, .ready)
        XCTAssertEqual(app.ownerId, owner)
        XCTAssertNil(app.authError)
        XCTAssertEqual(auth.signInCalls, 0)
        XCTAssertEqual(auth.signUpCalls, 1)
        XCTAssertEqual(app.library?.route, .onboarding)
    }

    func testSignupWithoutSessionStaysSignedOut() async {
        let auth = ScriptedAuth()
        auth.signUpResult = SignUpResult(ownerId: UUID(), needsEmailConfirmation: true)
        let app = makeApp(auth: auth, pets: InMemoryPetRepository())

        await app.submitAuth(email: "ada@example.com", password: "correct-horse", creatingAccount: true)

        XCTAssertEqual(app.gate, .signedOut)
        XCTAssertNil(app.ownerId)
        XCTAssertNil(app.library)
        XCTAssertEqual(app.authError, AuthErrorMessage.sessionMissingAfterSignUp)
        XCTAssertEqual(auth.signInCalls, 0)
    }

    func testMissingOwnerIsNotTreatedAsAuthenticated() async {
        let auth = ScriptedAuth()
        auth.signUpResult = SignUpResult(ownerId: nil, needsEmailConfirmation: false)
        let app = makeApp(auth: auth, pets: InMemoryPetRepository())

        await app.submitAuth(email: "ada@example.com", password: "correct-horse", creatingAccount: true)

        XCTAssertEqual(app.gate, .signedOut)
        XCTAssertNil(app.ownerId)
    }

    func testExistingUserCanSignIn() async throws {
        let owner = UUID()
        let auth = ScriptedAuth()
        auth.signInOwner = owner
        let pets = InMemoryPetRepository()
        _ = try await pets.upsert(samplePet(owner: owner, name: "Milo"))
        let app = makeApp(auth: auth, pets: pets)

        await app.submitAuth(email: "ada@example.com", password: "correct-horse", creatingAccount: false)

        XCTAssertEqual(app.gate, .ready)
        XCTAssertEqual(app.ownerId, owner)
        XCTAssertEqual(app.library?.pets.map(\.name), ["Milo"])
        XCTAssertEqual(app.library?.route, .home)
    }

    func testDuplicateAccountAndFailedSignupStayRecoverable() async {
        let auth = ScriptedAuth()
        auth.signUpError = TestAuthError("User already registered")
        let app = makeApp(auth: auth, pets: InMemoryPetRepository())

        await app.submitAuth(email: "ada@example.com", password: "correct-horse", creatingAccount: true)
        XCTAssertEqual(app.gate, .signedOut)
        XCTAssertEqual(app.authError, "An account with that email already exists. Sign in instead.")

        auth.signUpError = TestAuthError("network connection lost")
        await app.submitAuth(email: "ada@example.com", password: "correct-horse", creatingAccount: true)
        XCTAssertEqual(app.authError, "We couldn't reach Neo. Check your connection and try again.")
        XCTAssertNil(app.ownerId)
    }

    func testRepeatedSignupDoesNotStartASecondRequest() async {
        let auth = ScriptedAuth()
        auth.holdSignUp = true
        auth.signUpResult = SignUpResult(ownerId: UUID(), needsEmailConfirmation: false)
        let app = makeApp(auth: auth, pets: InMemoryPetRepository())

        let first = Task { await app.submitAuth(email: "ada@example.com", password: "correct-horse", creatingAccount: true) }
        await auth.waitUntilSignUpStarted()
        await app.submitAuth(email: "ada@example.com", password: "correct-horse", creatingAccount: true)
        auth.releaseSignUp()
        await first.value

        XCTAssertEqual(auth.signUpCalls, 1)
        XCTAssertEqual(app.gate, .ready)
    }

    func testPasswordRecoveryStillSendsAReset() async {
        let auth = ScriptedAuth()
        let app = makeApp(auth: auth, pets: InMemoryPetRepository())
        defer { UserDefaults.standard.set(false, forKey: AuthCallback.pendingRecoveryKey) }

        let sent = await app.sendPasswordReset(email: "ada@example.com")

        XCTAssertTrue(sent)
        XCTAssertEqual(auth.resetCalls, 1)
        XCTAssertEqual(app.gate, .signedOut)
        XCTAssertTrue(UserDefaults.standard.bool(forKey: AuthCallback.pendingRecoveryKey))
        XCTAssertNil(app.ownerId)
    }

    func testSignupDoesNotStoreThePassword() async {
        let password = "neo-session-password-9f3c"
        let auth = ScriptedAuth()
        auth.signUpResult = SignUpResult(ownerId: UUID(), needsEmailConfirmation: false)
        let app = makeApp(auth: auth, pets: InMemoryPetRepository())

        await app.submitAuth(email: "ada@example.com", password: password, creatingAccount: true)

        let stored = UserDefaults.standard.dictionaryRepresentation().values
            .compactMap { $0 as? String }
            .contains(password)
        XCTAssertFalse(stored)
        XCTAssertNotEqual(auth.lastPassword, "")
    }

    func testRouterSeparatesLoadingFailureOnboardingAndHome() {
        XCTAssertEqual(
            AuthenticatedRouter.route(phase: .loading, petCount: 0, onboardingComplete: false, showingFirstPetWelcome: false),
            .loadingPets
        )
        XCTAssertEqual(
            AuthenticatedRouter.route(phase: .failed, petCount: 0, onboardingComplete: false, showingFirstPetWelcome: false),
            .petLoadFailed
        )
        XCTAssertEqual(
            AuthenticatedRouter.route(phase: .loaded, petCount: 0, onboardingComplete: false, showingFirstPetWelcome: false),
            .onboarding
        )
        XCTAssertEqual(
            AuthenticatedRouter.route(phase: .loaded, petCount: 0, onboardingComplete: true, showingFirstPetWelcome: false),
            .addPet
        )
        XCTAssertEqual(
            AuthenticatedRouter.route(phase: .loaded, petCount: 2, onboardingComplete: true, showingFirstPetWelcome: false),
            .home
        )
        XCTAssertEqual(
            AuthenticatedRouter.route(phase: .failed, petCount: 1, onboardingComplete: true, showingFirstPetWelcome: false),
            .home
        )
        XCTAssertEqual(
            AuthenticatedRouter.route(phase: .loaded, petCount: 1, onboardingComplete: false, showingFirstPetWelcome: true),
            .firstPetWelcome
        )
    }

    func testFailedPetInventoryDoesNotOpenPetCreation() async {
        let owner = UUID()
        let defaults = isolatedDefaults()
        let library = PetLibrary(
            ownerId: owner,
            repository: UnavailablePets(),
            selection: InMemoryActivePetStore(),
            defaults: defaults
        )

        await library.refresh()

        XCTAssertEqual(library.phase, .failed)
        XCTAssertTrue(library.pets.isEmpty)
        XCTAssertEqual(library.route, .petLoadFailed)
    }

    func testNewAccountWithNoPetsStartsOnboardingAndRestartsThere() async {
        let owner = UUID()
        let defaults = isolatedDefaults()
        let pets = InMemoryPetRepository()
        let selection = InMemoryActivePetStore()
        let library = PetLibrary(ownerId: owner, repository: pets, selection: selection, defaults: defaults)

        await library.refresh()
        XCTAssertEqual(library.route, .onboarding)

        let restarted = PetLibrary(ownerId: owner, repository: pets, selection: selection, defaults: defaults)
        await restarted.refresh()
        XCTAssertEqual(restarted.route, .onboarding)
        XCTAssertFalse(OnboardingCompletion.isComplete(for: owner, defaults: defaults))
    }

    func testFirstPetWelcomeThenHomeUsesTheSavedName() async throws {
        let owner = UUID()
        let defaults = isolatedDefaults()
        let pets = InMemoryPetRepository()
        let library = PetLibrary(
            ownerId: owner,
            repository: pets,
            selection: InMemoryActivePetStore(),
            defaults: defaults
        )
        await library.refresh()
        let model = EditPetProfileViewModel(
            ownerId: owner,
            pet: nil,
            pets: pets,
            uploader: InMemoryMediaStore(),
            media: emptyMedia(),
            library: library
        )
        model.name = "Neo"
        model.species = .dog

        await model.save()

        XCTAssertTrue(model.didSave)
        XCTAssertEqual(library.route, .home)
        XCTAssertEqual(library.creationToast?.title, "Neo is ready!")
        XCTAssertEqual(library.creationToast?.detail, "Your pet profile has been created.")
        XCTAssertEqual(library.activePet?.name, "Neo")
        XCTAssertEqual(library.activePet?.ownerId, owner)
        let stored = try await pets.list(ownerId: owner)
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(stored.first?.ownerId, owner)
        XCTAssertTrue(OnboardingCompletion.isComplete(for: owner, defaults: defaults))

        let restarted = PetLibrary(
            ownerId: owner,
            repository: pets,
            selection: InMemoryActivePetStore(),
            defaults: defaults
        )
        await restarted.refresh()
        XCTAssertEqual(restarted.route, .home)
        XCTAssertEqual(restarted.activePet?.name, "Neo")
        XCTAssertNil(restarted.creationToast)
    }

    func testAdditionalPetSelectsTheNewProfile() async throws {
        let owner = UUID()
        let defaults = isolatedDefaults()
        OnboardingCompletion.markComplete(for: owner, defaults: defaults)
        let pets = InMemoryPetRepository()
        let milo = samplePet(owner: owner, name: "Milo")
        _ = try await pets.upsert(milo)
        let selection = InMemoryActivePetStore()
        selection.setActivePetId(milo.id, for: owner)
        let library = PetLibrary(ownerId: owner, repository: pets, selection: selection, defaults: defaults)
        await library.refresh()

        let model = EditPetProfileViewModel(
            ownerId: owner,
            pet: nil,
            pets: pets,
            uploader: InMemoryMediaStore(),
            media: emptyMedia(),
            library: library
        )
        model.name = "Luna"
        model.species = .cat
        await model.save()

        XCTAssertTrue(model.didSave)
        XCTAssertEqual(library.activePet?.name, "Luna")
        XCTAssertEqual(library.creationToast?.title, "Luna is ready!")
        XCTAssertFalse(library.showingFirstPetWelcome)
        XCTAssertEqual(library.route, .home)
        XCTAssertEqual(try await pets.list(ownerId: owner).count, 2)
        XCTAssertEqual(selection.activePetId(for: owner), library.activePet?.id)

        let firstToast = library.creationToast?.id
        library.select(milo)
        XCTAssertEqual(library.creationToast?.id, firstToast)
        library.dismissCreationToast()
        XCTAssertNil(library.creationToast)

        let editor = EditPetProfileViewModel(
            ownerId: owner,
            pet: library.activePet,
            pets: pets,
            uploader: InMemoryMediaStore(),
            media: emptyMedia(),
            library: library
        )
        editor.personality = "Quiet"
        await editor.save()
        XCTAssertTrue(editor.didSave)
        XCTAssertNil(library.creationToast)
    }

    func testFailedInsertKeepsTheDraftAndDoesNotAnnounceSuccess() async throws {
        let owner = UUID()
        let defaults = isolatedDefaults()
        let pets = RejectingPets()
        let library = PetLibrary(ownerId: owner, repository: pets, selection: InMemoryActivePetStore(), defaults: defaults)
        let model = EditPetProfileViewModel(
            ownerId: owner,
            pet: nil,
            pets: pets,
            uploader: InMemoryMediaStore(),
            media: emptyMedia(),
            library: library
        )
        model.name = "Neo"
        model.species = .dog
        model.personality = "Keeps this text"

        await model.save()

        XCTAssertFalse(model.didSave)
        XCTAssertFalse(model.isSaving)
        XCTAssertEqual(model.name, "Neo")
        XCTAssertEqual(model.personality, "Keeps this text")
        XCTAssertEqual(model.serverError, RepositoryError.remote.localizedDescription)
        XCTAssertNil(library.creationToast)
        XCTAssertFalse(library.showingFirstPetWelcome)
        XCTAssertFalse(OnboardingCompletion.isComplete(for: owner, defaults: defaults))
        XCTAssertTrue(try await pets.list(ownerId: owner).isEmpty)
    }

    func testCreatePetProfileWaitsForNameAndSpeciesOnly() async throws {
        let owner = UUID()
        let defaults = isolatedDefaults()
        let pets = InMemoryPetRepository()
        let library = PetLibrary(
            ownerId: owner,
            repository: pets,
            selection: InMemoryActivePetStore(),
            defaults: defaults
        )
        await library.refresh()
        let model = EditPetProfileViewModel(
            ownerId: owner,
            pet: nil,
            pets: pets,
            uploader: InMemoryMediaStore(),
            media: emptyMedia(),
            library: library
        )

        XCTAssertFalse(model.canSubmitProfile)
        XCTAssertEqual(model.requirementMessages, ["Name is required", "Species is required"])
        model.breed = ""
        model.weightText = ""
        model.favoriteToy = ""
        XCTAssertFalse(model.requirementMessages.contains { $0.localizedCaseInsensitiveContains("breed") })
        XCTAssertFalse(model.requirementMessages.contains { $0.localizedCaseInsensitiveContains("weight") })

        model.name = "Neo"
        model.species = .dog
        XCTAssertTrue(model.canSubmitProfile)
        XCTAssertTrue(model.requirementMessages.isEmpty)

        model.weightText = "heavy"
        XCTAssertFalse(model.canSubmitProfile)
        XCTAssertEqual(model.requirementMessages, ["Enter a valid weight"])
        await model.save()
        XCTAssertFalse(model.didSave)
        XCTAssertFalse(OnboardingCompletion.isComplete(for: owner, defaults: defaults))
        XCTAssertEqual(library.route, .onboarding)
        XCTAssertNil(library.creationToast)
        XCTAssertTrue(try await pets.list(ownerId: owner).isEmpty)
    }

    func testANewerCreationToastSurvivesAStaleDismissal() async throws {
        XCTAssertEqual(PetCreationToastTiming.visibleSeconds, 3)
        let owner = UUID()
        let defaults = isolatedDefaults()
        OnboardingCompletion.markComplete(for: owner, defaults: defaults)
        let pets = InMemoryPetRepository()
        let library = PetLibrary(
            ownerId: owner,
            repository: pets,
            selection: InMemoryActivePetStore(),
            defaults: defaults
        )
        let first = EditPetProfileViewModel(
            ownerId: owner,
            pet: nil,
            pets: pets,
            uploader: InMemoryMediaStore(),
            media: emptyMedia(),
            library: library
        )
        first.name = "Neo"
        first.species = .dog
        await first.save()
        let firstToast = try XCTUnwrap(library.creationToast)

        let second = EditPetProfileViewModel(
            ownerId: owner,
            pet: nil,
            pets: pets,
            uploader: InMemoryMediaStore(),
            media: emptyMedia(),
            library: library
        )
        second.name = "Ada"
        second.species = .cat
        await second.save()
        let secondToast = try XCTUnwrap(library.creationToast)
        XCTAssertNotEqual(firstToast.id, secondToast.id)
        XCTAssertEqual(secondToast.title, "Ada is ready!")

        library.dismissCreationToast(matching: firstToast.id)
        XCTAssertEqual(library.creationToast?.id, secondToast.id)
        library.dismissCreationToast(matching: secondToast.id)
        XCTAssertNil(library.creationToast)
        XCTAssertFalse(defaults.dictionaryRepresentation().values.contains { "\($0)".contains("is ready") })
    }

    func testPhotoUploadFailureDoesNotCreateAPet() async throws {
        let owner = UUID()
        let pets = InMemoryPetRepository()
        let library = PetLibrary(ownerId: owner, repository: pets, selection: InMemoryActivePetStore(), defaults: isolatedDefaults())
        let model = EditPetProfileViewModel(
            ownerId: owner,
            pet: nil,
            pets: pets,
            uploader: FailingUploader(),
            media: emptyMedia(),
            library: library
        )
        model.name = "Neo"
        model.species = .dog
        model.photoJPEG = Data([0x01, 0x02])

        await model.save()

        XCTAssertFalse(model.didSave)
        XCTAssertFalse(model.isSaving)
        XCTAssertEqual(model.photoJPEG, Data([0x01, 0x02]))
        XCTAssertEqual(model.serverError, RepositoryError.remote.localizedDescription)
        XCTAssertNil(library.creationToast)
        XCTAssertTrue(try await pets.list(ownerId: owner).isEmpty)
    }

    func testSwitcherOpensForOnePetAndAnyLargerSet() {
        XCTAssertFalse(PetSwitcherAccess.opensMenu(canSwitch: true, petCount: 0))
        XCTAssertTrue(PetSwitcherAccess.opensMenu(canSwitch: true, petCount: 1))
        XCTAssertTrue(PetSwitcherAccess.opensMenu(canSwitch: true, petCount: 3))
        XCTAssertFalse(PetSwitcherAccess.opensMenu(canSwitch: false, petCount: 3))
        XCTAssertEqual(PetSwitcherAccess.detail(breed: "  ", species: "Cat"), "Cat")
        XCTAssertEqual(PetSwitcherAccess.detail(breed: "Tabby", species: "Cat"), "Tabby")
    }

    func testThreePetsSwitchPersistAndFallBack() async throws {
        let owner = UUID()
        let other = UUID()
        let defaults = isolatedDefaults()
        let pets = InMemoryPetRepository()
        let milo = samplePet(owner: owner, name: "Milo", createdAt: Date(timeIntervalSince1970: 30))
        let luna = samplePet(owner: owner, name: "Luna", createdAt: Date(timeIntervalSince1970: 20))
        let ada = samplePet(owner: owner, name: "Ada", createdAt: Date(timeIntervalSince1970: 10))
        let stranger = samplePet(owner: other, name: "Secret", createdAt: Date(timeIntervalSince1970: 40))
        _ = try await pets.upsert(milo)
        _ = try await pets.upsert(luna)
        _ = try await pets.upsert(ada)
        _ = try await pets.upsert(stranger)
        let selection = InMemoryActivePetStore()
        selection.setActivePetId(UUID(), for: owner)
        let library = PetLibrary(ownerId: owner, repository: pets, selection: selection, defaults: defaults)

        await library.refresh()
        XCTAssertEqual(library.pets.map(\.name), ["Milo", "Luna", "Ada"])
        XCTAssertEqual(library.activePet?.id, milo.id)

        library.select(luna)
        library.select(stranger)
        XCTAssertEqual(library.activePet?.id, luna.id)

        let restarted = PetLibrary(ownerId: owner, repository: pets, selection: selection, defaults: defaults)
        await restarted.refresh()
        XCTAssertEqual(restarted.activePet?.id, luna.id)

        restarted.noteDeleted(luna.id)
        XCTAssertEqual(restarted.activePet?.id, milo.id)
        restarted.noteDeleted(milo.id)
        restarted.noteDeleted(ada.id)
        XCTAssertNil(restarted.activePet)
        XCTAssertEqual(restarted.route, .addPet)
        XCTAssertNotEqual(
            OnboardingCompletion.isComplete(for: owner, defaults: defaults),
            OnboardingCompletion.isComplete(for: other, defaults: defaults)
        )
    }

    func testAccountScopedOnboardingDoesNotCrossAccounts() {
        let defaults = isolatedDefaults()
        let ada = UUID()
        let milo = UUID()
        OnboardingCompletion.markComplete(for: ada, defaults: defaults)
        XCTAssertTrue(OnboardingCompletion.isComplete(for: ada, defaults: defaults))
        XCTAssertFalse(OnboardingCompletion.isComplete(for: milo, defaults: defaults))
        XCTAssertNotEqual(OnboardingCompletion.key(ada), OnboardingCompletion.key(milo))
    }

    func testSwitchingPetsClearsThePreviousMomentListImmediately() async throws {
        let owner = UUID()
        let milo = samplePet(owner: owner, name: "Milo")
        let luna = samplePet(owner: owner, name: "Luna")
        let moments = InMemoryMomentRepository()
        _ = try await moments.upsert(sampleMoment(owner: owner, pet: milo.id, title: "Park"))
        let model = PetMomentsViewModel(
            repository: moments,
            media: emptyMedia(),
            board: MomentBoard()
        )

        await model.load(pet: milo)
        XCTAssertEqual(model.moments.map(\.title), ["Park"])

        model.prepareDisplay(for: luna.id)
        XCTAssertTrue(model.moments.isEmpty)
        XCTAssertNil(model.latestAdded)
        XCTAssertEqual(model.presentation(for: luna), .loading)

        await model.load(pet: luna)
        XCTAssertTrue(model.moments.isEmpty)
        XCTAssertEqual(model.presentation(for: luna), .empty)
    }

    func testOneAccountCannotReadAnotherAccountsPets() async throws {
        let ada = UUID()
        let milo = UUID()
        let pets = InMemoryPetRepository()
        let adaPet = samplePet(owner: ada, name: "Neo")
        let secret = samplePet(owner: milo, name: "Secret")
        _ = try await pets.upsert(adaPet)
        _ = try await pets.upsert(secret)

        let visible = try await pets.list(ownerId: ada)
        XCTAssertEqual(visible.map(\.name), ["Neo"])
        do {
            _ = try await pets.pet(id: adaPet.id, ownerId: milo)
            XCTFail("Another account should not read this pet")
        } catch {
            XCTAssertEqual(error as? RepositoryError, .notFound)
        }
    }

    private func makeApp(auth: ScriptedAuth, pets: InMemoryPetRepository) -> AppModel {
        let dependencies = AppDependencies(
            auth: auth,
            pets: pets,
            moments: InMemoryMomentRepository(),
            memories: InMemoryMemoryRepository(),
            media: emptyMedia(),
            uploader: InMemoryMediaStore(),
            selection: InMemoryActivePetStore(),
            accountDeletion: UnusedAccountDeletion()
        )
        return AppModel(dependencies: dependencies, configurationState: .missing)
    }

    private func isolatedDefaults() -> UserDefaults {
        UserDefaults(suiteName: "neo.tests.\(UUID().uuidString)")!
    }

    private func emptyMedia() -> SignedMediaURLCache {
        SignedMediaURLCache(signer: SilentSigner())
    }

    private func samplePet(owner: UUID, name: String, createdAt: Date = Date()) -> Pet {
        Pet(
            id: UUID(),
            ownerId: owner,
            name: name,
            species: .dog,
            breed: "",
            birthday: nil,
            gender: .unknown,
            adoptionDate: nil,
            weightValue: nil,
            weightUnit: .pounds,
            microchipId: nil,
            photoPath: nil,
            bio: "",
            favoriteToy: nil,
            isFavorite: false,
            createdAt: createdAt,
            updatedAt: createdAt
        )
    }

    private func sampleMoment(owner: UUID, pet: UUID, title: String) -> PetMoment {
        let now = Date()
        return PetMoment(
            id: UUID(),
            ownerId: owner,
            petId: pet,
            title: title,
            caption: "",
            category: .daily,
            momentDate: now,
            isFavorite: false,
            media: [],
            createdAt: now,
            updatedAt: now
        )
    }
}

private struct TestAuthError: Error, CustomStringConvertible {
    var description: String
    init(_ description: String) { self.description = description }
}

private final class ScriptedAuth: AuthServicing, @unchecked Sendable {
    var signUpResult = SignUpResult(ownerId: nil, needsEmailConfirmation: true)
    var signUpError: Error?
    var signInOwner: UUID?
    var holdSignUp = false
    private(set) var signUpCalls = 0
    private(set) var signInCalls = 0
    private(set) var resetCalls = 0
    private(set) var lastPassword = ""
    private var started: CheckedContinuation<Void, Never>?
    private var release: CheckedContinuation<Void, Never>?

    func restoreSession() async throws -> UUID? { nil }

    func signIn(email: String, password: String) async throws -> UUID {
        signInCalls += 1
        lastPassword = password
        guard let signInOwner else { throw RepositoryError.remote }
        return signInOwner
    }

    func signUp(email: String, password: String) async throws -> SignUpResult {
        signUpCalls += 1
        lastPassword = password
        if holdSignUp {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                release = continuation
                started?.resume()
                started = nil
            }
        }
        if let signUpError { throw signUpError }
        return signUpResult
    }

    func waitUntilSignUpStarted() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            if signUpCalls > 0, release != nil {
                continuation.resume()
            } else {
                started = continuation
            }
        }
    }

    func releaseSignUp() {
        release?.resume()
        release = nil
    }

    func sendPasswordReset(email: String) async throws {
        resetCalls += 1
    }

    func signOut() async throws {}
}

private actor RejectingPets: PetRepository {
    func list(ownerId: UUID) async throws -> [Pet] { [] }
    func pet(id: UUID, ownerId: UUID) async throws -> Pet { throw RepositoryError.notFound }
    func upsert(_ pet: Pet) async throws -> Pet { throw RepositoryError.remote }
}

private final class UnavailablePets: PetRepository, @unchecked Sendable {
    func list(ownerId: UUID) async throws -> [Pet] { throw RepositoryError.remote }
    func pet(id: UUID, ownerId: UUID) async throws -> Pet { throw RepositoryError.notFound }
    func upsert(_ pet: Pet) async throws -> Pet { throw RepositoryError.remote }
}

private final class FailingUploader: MediaUploading, @unchecked Sendable {
    func uploadJPEG(_ data: Data, ownerId: UUID, petId: UUID) async throws -> String {
        throw RepositoryError.remote
    }
}

private final class UnusedAccountDeletion: AccountDeleting, @unchecked Sendable {
    func deleteAuthenticatedAccount(password: String) async throws {}
}

private struct SilentSigner: MediaSigning {
    func signedURL(for path: String, expiresIn: Int) async throws -> URL {
        throw RepositoryError.notFound
    }
}
