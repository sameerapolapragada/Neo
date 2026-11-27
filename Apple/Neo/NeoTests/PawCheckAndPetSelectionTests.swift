import XCTest
@testable import Neo

@MainActor
final class PawCheckAndPetSelectionTests: XCTestCase {
    func testPawCheckStartsBlankAndKeepsNotSureDistinct() async throws {
        let pet = makePet(name: "Milo")
        let store = InMemoryWellnessStore()
        let model = PawCheckViewModel(pet: pet, wellness: store)
        XCTAssertNil(model.appetite)
        XCTAssertNil(model.energy)
        XCTAssertNil(model.mood)
        XCTAssertTrue(model.observations.isEmpty)
        XCTAssertFalse(model.canSave)
        XCTAssertEqual(PawAppetite.normal.rawValue, "normal")
        XCTAssertEqual(PawAppetite.normal.title, "As usual")
        XCTAssertEqual(PawAppetite.unsure.title, "Not sure")
        XCTAssertNotEqual(PawAppetite.unsure, PawAppetite.normal)

        await model.save()
        XCTAssertEqual(model.errorMessage, PawCheck.emptySaveMessage)
        let empty = try await store.pawChecks(petId: pet.id, ownerId: pet.ownerId)
        XCTAssertTrue(empty.isEmpty)

        model.appetite = .unsure
        model.energy = .lower
        await model.save()
        let saved = try await store.pawChecks(petId: pet.id, ownerId: pet.ownerId)
        XCTAssertEqual(saved.count, 1)
        XCTAssertEqual(saved.first?.appetite, .unsure)
        XCTAssertNil(saved.first?.mood)
        XCTAssertNotEqual(saved.first?.appetite, .normal)
    }

    func testPartialCheckInAndObservationExclusivity() async throws {
        let pet = makePet(name: "Milo")
        let store = InMemoryWellnessStore()
        let model = PawCheckViewModel(pet: pet, wellness: store)
        model.mood = .quiet
        await model.save()
        var saved = try XCTUnwrap(try await store.pawChecks(petId: pet.id, ownerId: pet.ownerId).first)
        XCTAssertEqual(saved.mood, .quiet)
        XCTAssertNil(saved.appetite)
        XCTAssertNil(saved.energy)

        model.toggle(.nothingNoticed)
        model.toggle(.vomiting)
        XCTAssertEqual(model.observations, [.vomiting])
        model.toggle(.nothingNoticed)
        XCTAssertEqual(model.observations, [.nothingNoticed])
        await model.save()
        saved = try XCTUnwrap(try await store.pawChecks(petId: pet.id, ownerId: pet.ownerId).first)
        XCTAssertEqual(saved.observations, [.nothingNoticed])
        XCTAssertEqual(PawCheckRules.guidance(for: [.looseStool]), .concerning)
        XCTAssertEqual(PawCheckRules.guidance(for: [.vomiting]), .urgent)
        XCTAssertFalse(PawCheck.urgentVeterinaryPrompt.localizedCaseInsensitiveContains("diagnosis"))
        XCTAssertFalse(PawCheck.urgentVeterinaryPrompt.localizedCaseInsensitiveContains("healthy"))
    }

    func testExistingDailyCheckOpensForEditing() async throws {
        let pet = makePet(name: "Milo")
        let store = InMemoryWellnessStore()
        var existing = makeCheck(pet: pet)
        existing.appetite = .less
        let first = try await store.save(existing, pet: pet)
        let model = PawCheckViewModel(pet: pet, wellness: store, now: existing.observationDate)
        await model.load()
        XCTAssertEqual(model.appetite, .less)
        XCTAssertNil(model.mood)
        model.mood = .playful
        await model.save()
        let history = try await store.pawChecks(petId: pet.id, ownerId: pet.ownerId)
        XCTAssertEqual(history.count, 1)
        XCTAssertEqual(history.first?.id, first.id)
        XCTAssertEqual(history.first?.appetite, .less)
        XCTAssertEqual(history.first?.mood, .playful)
    }

    func testSavedSummaryKeepsEveryAnswerAndTimelineUsesTheSameLabels() async throws {
        let pet = makePet(name: "Milo")
        let store = InMemoryWellnessStore()
        let model = PawCheckViewModel(pet: pet, wellness: store)
        model.appetite = .normal
        model.energy = .unsure
        model.mood = .quiet
        model.toggle(.scratching)
        model.note = "Still asking for dinner."
        let created = Date()
        await model.save()

        let saved = try XCTUnwrap(model.savedCheck)
        XCTAssertTrue(model.showsSavedSummary)
        XCTAssertEqual(saved.appetite, .normal)
        XCTAssertEqual(saved.energy, .unsure)
        XCTAssertEqual(saved.mood, .quiet)
        XCTAssertEqual(saved.observations, [.scratching])
        XCTAssertEqual(saved.note, "Still asking for dinner.")
        XCTAssertEqual(saved.createdAt.timeIntervalSince(created), 0, accuracy: 5)
        let answers = PawCheckSummary.primaryAnswers(saved)
        XCTAssertEqual(answers.map(\.label), ["Appetite", "Energy", "Mood & behavior"])
        XCTAssertEqual(answers.map(\.value), ["As usual", "Not sure", "Quieter than usual"])
        XCTAssertEqual(answers.map(\.symbol), ["fork.knife", "bolt", "face.smiling"])
        let timeline = PawCheckSummary.timelineText(saved)
        XCTAssertEqual(TimelineAssembly.pawMetadata(saved), timeline)
        XCTAssertTrue(timeline?.contains("Appetite: As usual") == true)
        XCTAssertTrue(timeline?.contains("Energy: Not sure") == true)
        XCTAssertTrue(timeline?.contains("Mood: Quieter than usual") == true)
        XCTAssertTrue(timeline?.contains("Scratching") == true)
        XCTAssertTrue(timeline?.contains("Still asking for dinner.") == true)

        model.beginEditing()
        XCTAssertFalse(model.showsSavedSummary)
        XCTAssertEqual(model.appetite, .normal)
        XCTAssertEqual(model.energy, .unsure)
        XCTAssertEqual(model.mood, .quiet)
        model.appetite = .less
        await model.save()
        let edited = try XCTUnwrap(model.savedCheck)
        XCTAssertEqual(edited.id, saved.id)
        XCTAssertEqual(edited.appetite, .less)
        XCTAssertEqual(edited.energy, .unsure)
        XCTAssertEqual(edited.mood, .quiet)
        XCTAssertEqual(edited.createdAt, saved.createdAt)
        XCTAssertEqual(try await store.pawChecks(petId: pet.id, ownerId: pet.ownerId).count, 1)

        model.beginEditing()
        model.energy = .lower
        await model.save()
        let energyEdit = try XCTUnwrap(model.savedCheck)
        XCTAssertEqual(energyEdit.appetite, .less)
        XCTAssertEqual(energyEdit.energy, .lower)
        XCTAssertEqual(energyEdit.mood, .quiet)

        let unanswered = PawCheckSummary.primaryAnswers(makeCheck(pet: pet))
        XCTAssertEqual(unanswered.map(\.value), [PawCheckSummary.unanswered, PawCheckSummary.unanswered, PawCheckSummary.unanswered])
        XCTAssertFalse(unanswered.map(\.value).contains("As usual"))
    }

    func testPawCheckPayloadKeepsUnansweredAnswersAsNull() throws {
        let pet = makePet(name: "Milo")
        var check = makeCheck(pet: pet)
        check.appetite = .less
        check.mood = .unsure
        let data = try JSONEncoder().encode(PawCheckRow(check))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(object["appetite"] as? String, "less")
        XCTAssertTrue(object["energy"] is NSNull)
        XCTAssertEqual(object["mood"] as? String, "unsure")
        XCTAssertTrue(object["note"] is NSNull)
        let decoded = try JSONDecoder().decode(PawCheckRow.self, from: data).check()
        XCTAssertEqual(decoded.appetite, .less)
        XCTAssertNil(decoded.energy)
        XCTAssertEqual(decoded.mood, .unsure)
        XCTAssertEqual(PawCheckSummary.primaryAnswers(decoded).map(\.value), ["Eating less", "Not answered", "Not sure"])
    }

    func testPawCheckKeepsAnswersWhenSavingFails() async {
        let pet = makePet(name: "Milo")
        let model = PawCheckViewModel(pet: pet, wellness: FailingWellness())
        model.note = "Skipped breakfast"
        await model.save()
        XCTAssertEqual(model.errorMessage, RepositoryError.remote.localizedDescription)
        XCTAssertEqual(model.note, "Skipped breakfast")
        XCTAssertEqual(model.pet.id, pet.id)
        XCTAssertNil(model.savedCheck)
        XCTAssertFalse(model.showsSavedSummary)
    }

    func testSelectionPersistenceDeletionAndAccountIsolation() async throws {
        let ownerA = UUID()
        let ownerB = UUID()
        let store = InMemoryActivePetStore()
        let petsA = InMemoryPetRepository()
        let milo = makePet(owner: ownerA, name: "Milo")
        let luna = makePet(owner: ownerA, name: "Luna")
        let other = makePet(owner: ownerB, name: "Other")
        _ = try await petsA.upsert(milo)
        _ = try await petsA.upsert(luna)
        let libraryA = PetLibrary(ownerId: ownerA, repository: petsA, selection: store)
        await libraryA.refresh()
        libraryA.select(luna)
        XCTAssertEqual(libraryA.activePet?.id, luna.id)
        libraryA.select(other)
        XCTAssertEqual(libraryA.activePet?.id, luna.id)
        XCTAssertEqual(store.activePetId(for: ownerA), luna.id)

        let defaults = UserDefaults(suiteName: "neo.pet-selection.tests")!
        defaults.removePersistentDomain(forName: "neo.pet-selection.tests")
        let persisted = UserDefaultsActivePetStore(defaults: defaults)
        persisted.setActivePetId(luna.id, for: ownerA)
        let restored = PetLibrary(ownerId: ownerA, repository: petsA, selection: persisted)
        XCTAssertEqual(restored.activePetId, luna.id)
        await restored.refresh()
        XCTAssertEqual(restored.activePet?.name, "Luna")

        persisted.setActivePetId(UUID(), for: ownerA)
        let recovered = PetLibrary(ownerId: ownerA, repository: petsA, selection: persisted)
        await recovered.refresh()
        let valid = try XCTUnwrap(recovered.activePet)
        XCTAssertTrue([milo.id, luna.id].contains(valid.id))
        XCTAssertEqual(persisted.activePetId(for: ownerA), valid.id)

        let petsB = InMemoryPetRepository()
        _ = try await petsB.upsert(other)
        let libraryB = PetLibrary(ownerId: ownerB, repository: petsB, selection: store)
        libraryB.select(other)
        XCTAssertEqual(store.activePetId(for: ownerB), other.id)
        XCTAssertEqual(store.activePetId(for: ownerA), luna.id)

        store.setActivePetId(nil, for: ownerA)
        XCTAssertNil(store.activePetId(for: ownerA))
        XCTAssertEqual(store.activePetId(for: ownerB), other.id)

        libraryA.noteDeleted(libraryA.activePet?.id ?? luna.id)
        XCTAssertNotEqual(libraryA.activePet?.id, luna.id)
        libraryA.noteDeleted(libraryA.activePet?.id ?? milo.id)
        XCTAssertNil(libraryA.activePet)
        XCTAssertNil(store.activePetId(for: ownerA))
    }

    func testCreationRecordsStayWithTheChosenPet() async throws {
        let owner = UUID()
        let pets = InMemoryPetRepository()
        let moments = InMemoryMomentRepository()
        let wellness = InMemoryWellnessStore()
        let milo = makePet(owner: owner, name: "Milo")
        let luna = makePet(owner: owner, name: "Luna")
        _ = try await pets.upsert(milo)
        _ = try await pets.upsert(luna)

        let moment = CreatePetMomentViewModel(
            ownerId: owner,
            petId: milo.id,
            pets: pets,
            moments: moments,
            uploader: InMemoryMediaStore(),
            petName: milo.name
        )
        moment.title = "Breakfast"
        XCTAssertFalse(moment.assignPet(makePet(owner: UUID(), name: "Stranger")))
        XCTAssertEqual(moment.petId, milo.id)
        XCTAssertTrue(moment.assignPet(luna))
        XCTAssertEqual(moment.petName, "Luna")
        XCTAssertNil(moment.addJPEG(Data([0xFF, 0xD8, 0xFF, 0xD9])))
        await moment.save()
        let savedMoments = try await moments.list(petId: luna.id, ownerId: owner)
        XCTAssertEqual(savedMoments.map(\.petId), [luna.id])
        let miloMoments = try await moments.list(petId: milo.id, ownerId: owner)
        XCTAssertTrue(miloMoments.isEmpty)

        let checkModel = PawCheckViewModel(pet: milo, wellness: wellness)
        checkModel.appetite = .more
        await checkModel.save()
        await checkModel.adopt(luna)
        XCTAssertEqual(checkModel.pet.id, luna.id)
        XCTAssertNil(checkModel.appetite)
        checkModel.energy = .higher
        await checkModel.save()
        let miloChecks = try await wellness.pawChecks(petId: milo.id, ownerId: owner)
        let lunaChecks = try await wellness.pawChecks(petId: luna.id, ownerId: owner)
        XCTAssertEqual(miloChecks.map(\.appetite), [.more])
        XCTAssertEqual(lunaChecks.map(\.energy), [.higher])
        XCTAssertNil(lunaChecks.first?.appetite)

        let weights = WeightTrackerViewModel(pet: milo, wellness: wellness, profileWeight: milo.weightLabel())
        weights.draftText = "12"
        await weights.saveDraft()
        await weights.adopt(luna)
        weights.draftText = "9"
        await weights.saveDraft()
        let miloWeights = try await wellness.weightEntries(petId: milo.id, ownerId: owner)
        let lunaWeights = try await wellness.weightEntries(petId: luna.id, ownerId: owner)
        XCTAssertEqual(miloWeights.map(\.petId), [milo.id])
        XCTAssertEqual(lunaWeights.map(\.petId), [luna.id])
        XCTAssertEqual(miloWeights.first?.weightValue, 12)
        XCTAssertEqual(lunaWeights.first?.weightValue, 9)
    }

    func testLatePawCheckResponseCannotReplaceTheCurrentPet() async throws {
        let owner = UUID()
        let milo = makePet(owner: owner, name: "Milo")
        let luna = makePet(owner: owner, name: "Luna")
        let store = InMemoryWellnessStore()
        var miloCheck = makeCheck(pet: milo)
        miloCheck.appetite = .less
        var lunaCheck = makeCheck(pet: luna)
        lunaCheck.appetite = .more
        _ = try await store.save(miloCheck, pet: milo)
        _ = try await store.save(lunaCheck, pet: luna)
        let gated = GatedWellness(inner: store)
        let model = PawCheckViewModel(pet: milo, wellness: gated, now: miloCheck.observationDate)
        async let ready: Void = gated.waitUntilHeld()
        async let loading: Void = model.load()
        await ready
        await model.adopt(luna)
        gated.release()
        await loading
        XCTAssertEqual(model.pet.id, luna.id)
        XCTAssertEqual(model.appetite, .more)
        let stillMilo = try await store.pawChecks(petId: milo.id, ownerId: owner)
        XCTAssertEqual(stillMilo.first?.appetite, .less)
    }

    func testLateMomentResponseCannotReplaceTheCurrentPet() async throws {
        let owner = UUID()
        let milo = makePet(owner: owner, name: "Milo")
        let luna = makePet(owner: owner, name: "Luna")
        let repository = InMemoryMomentRepository()
        _ = try await repository.upsert(makeMoment(pet: milo, title: "Milo nap"))
        _ = try await repository.upsert(makeMoment(pet: luna, title: "Luna walk"))
        let slow = SlowMomentRepository(inner: repository)
        let model = PetMomentsViewModel(repository: slow, media: SignedMediaURLCache(signer: EmptyMomentSigner()))
        async let ready: Void = slow.waitUntilHeld()
        async let loading: Void = model.load(pet: milo)
        await ready
        await model.load(pet: luna)
        slow.release()
        await loading
        XCTAssertEqual(model.moments.map(\.title), ["Luna walk"])
    }

    func testTimelineKeepsAnotherPetsRecordsOut() {
        let owner = UUID()
        let milo = makePet(owner: owner, name: "Milo")
        let luna = makePet(owner: owner, name: "Luna")
        var foreign = makeCheck(pet: luna)
        foreign.appetite = .less
        foreign.note = "Not Milo"
        let events = TimelineAssembly.events(
            pet: milo,
            moments: [makeMoment(pet: luna, title: "Wrong pet")],
            checks: [foreign],
            weights: []
        )
        XCTAssertFalse(events.contains { $0.title == "Wrong pet" || $0.title == "Paw Check" })
        let own = TimelineAssembly.events(
            pet: milo,
            moments: [makeMoment(pet: milo, title: "Morning")],
            checks: [],
            weights: []
        )
        XCTAssertEqual(own.map(\.title), ["Morning"])
    }

    private func makePet(owner: UUID = UUID(), name: String) -> Pet {
        let now = Date()
        return Pet(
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
            createdAt: now,
            updatedAt: now
        )
    }

    private func makeCheck(pet: Pet) -> PawCheck {
        PawCheck(
            id: UUID(),
            ownerId: pet.ownerId,
            petId: pet.id,
            observationDate: Date(),
            appetite: nil,
            energy: nil,
            mood: nil,
            observations: [],
            note: nil,
            source: PawCheck.sourceOwnerReported,
            createdAt: Date(),
            updatedAt: Date()
        )
    }

    private func makeMoment(pet: Pet, title: String) -> PetMoment {
        let now = Date()
        return PetMoment(
            id: UUID(),
            ownerId: pet.ownerId,
            petId: pet.id,
            title: title,
            caption: title,
            category: .daily,
            momentDate: now,
            isFavorite: false,
            media: [],
            createdAt: now,
            updatedAt: now
        )
    }
}

private final class FailingWellness: PetWellnessRepository, @unchecked Sendable {
    func pawChecks(petId: UUID, ownerId: UUID) async throws -> [PawCheck] { throw RepositoryError.remote }
    func save(_ check: PawCheck, pet: Pet) async throws -> PawCheck { throw RepositoryError.remote }
    func weightEntries(petId: UUID, ownerId: UUID) async throws -> [WeightEntry] { throw RepositoryError.remote }
    func save(_ entry: WeightEntry, pet: Pet) async throws -> WeightEntry { throw RepositoryError.remote }
    func deleteWeight(id: UUID, petId: UUID, ownerId: UUID) async throws { throw RepositoryError.remote }
    func deletePet(id: UUID, ownerId: UUID) async throws {}
    func deleteOwner(_ ownerId: UUID) async throws {}
}

private final class GatedWellness: PetWellnessRepository, @unchecked Sendable {
    let inner: InMemoryWellnessStore
    private let lock = NSLock()
    private var shouldHold = true
    private var gate: CheckedContinuation<Void, Never>?
    private var signal: CheckedContinuation<Void, Never>?

    init(inner: InMemoryWellnessStore) {
        self.inner = inner
    }

    func waitUntilHeld() async {
        await withCheckedContinuation { continuation in
            lock.lock()
            if gate != nil {
                lock.unlock()
                continuation.resume()
            } else {
                signal = continuation
                lock.unlock()
            }
        }
    }

    func release() {
        lock.lock()
        let continuation = gate
        gate = nil
        lock.unlock()
        continuation?.resume()
    }

    func pawChecks(petId: UUID, ownerId: UUID) async throws -> [PawCheck] {
        let hold = lock.withLock { () -> Bool in
            if shouldHold {
                shouldHold = false
                return true
            }
            return false
        }
        if hold {
            await withCheckedContinuation { continuation in
                lock.lock()
                gate = continuation
                let pending = signal
                signal = nil
                lock.unlock()
                pending?.resume()
            }
        }
        return try await inner.pawChecks(petId: petId, ownerId: ownerId)
    }

    func save(_ check: PawCheck, pet: Pet) async throws -> PawCheck { try await inner.save(check, pet: pet) }
    func weightEntries(petId: UUID, ownerId: UUID) async throws -> [WeightEntry] {
        try await inner.weightEntries(petId: petId, ownerId: ownerId)
    }
    func save(_ entry: WeightEntry, pet: Pet) async throws -> WeightEntry { try await inner.save(entry, pet: pet) }
    func deleteWeight(id: UUID, petId: UUID, ownerId: UUID) async throws {
        try await inner.deleteWeight(id: id, petId: petId, ownerId: ownerId)
    }
    func deletePet(id: UUID, ownerId: UUID) async throws { try await inner.deletePet(id: id, ownerId: ownerId) }
    func deleteOwner(_ ownerId: UUID) async throws { try await inner.deleteOwner(ownerId) }
}

private final class SlowMomentRepository: MomentRepository, @unchecked Sendable {
    let inner: InMemoryMomentRepository
    private let lock = NSLock()
    private var shouldHold = true
    private var gate: CheckedContinuation<Void, Never>?
    private var signal: CheckedContinuation<Void, Never>?

    init(inner: InMemoryMomentRepository) {
        self.inner = inner
    }

    func waitUntilHeld() async {
        await withCheckedContinuation { continuation in
            lock.lock()
            if gate != nil {
                lock.unlock()
                continuation.resume()
            } else {
                signal = continuation
                lock.unlock()
            }
        }
    }

    func release() {
        lock.lock()
        let continuation = gate
        gate = nil
        lock.unlock()
        continuation?.resume()
    }

    func page(
        petId: UUID,
        ownerId: UUID,
        category: MomentCategory?,
        cursor: MomentCursor?,
        limit: Int
    ) async throws -> MomentPage {
        let hold = lock.withLock { () -> Bool in
            if shouldHold {
                shouldHold = false
                return true
            }
            return false
        }
        if hold {
            await withCheckedContinuation { continuation in
                lock.lock()
                gate = continuation
                let pending = signal
                signal = nil
                lock.unlock()
                pending?.resume()
            }
        }
        return try await inner.page(petId: petId, ownerId: ownerId, category: category, cursor: cursor, limit: limit)
    }

    func list(petId: UUID, ownerId: UUID) async throws -> [PetMoment] {
        try await inner.list(petId: petId, ownerId: ownerId)
    }
    func moment(id: UUID, petId: UUID, ownerId: UUID) async throws -> PetMoment {
        try await inner.moment(id: id, petId: petId, ownerId: ownerId)
    }
    func upsert(_ moment: PetMoment) async throws -> PetMoment { try await inner.upsert(moment) }
    func setFavorite(id: UUID, petId: UUID, ownerId: UUID, isFavorite: Bool) async throws -> PetMoment {
        try await inner.setFavorite(id: id, petId: petId, ownerId: ownerId, isFavorite: isFavorite)
    }
    func delete(id: UUID, ownerId: UUID) async throws { try await inner.delete(id: id, ownerId: ownerId) }
}

private actor EmptyMomentSigner: MediaSigning {
    func signedURL(for path: String, expiresIn: Int) async throws -> URL {
        throw RepositoryError.notFound
    }
}
