import Charts
import SwiftUI

struct PetCareLinks: View {
    var pet: Pet
    var library: PetLibrary
    var editing: ProfileEditingDependencies

    var body: some View {
        VStack(alignment: .leading, spacing: NeoSpacing.sm) {
            if let wellness = editing.wellness {
                NavigationLink {
                    PawCheckView(pet: pet, library: library, editing: editing, wellness: wellness)
                } label: {
                    careRow(
                        systemImage: "sun.max",
                        title: "Daily Paw Check",
                        message: "A few seconds to note how \(pet.name) seems today."
                    )
                }
                .accessibilityIdentifier("openPawCheck")
                NavigationLink {
                    WeightTrackerView(pet: pet, library: library, editing: editing, wellness: wellness, profileWeight: pet.weightLabel())
                } label: {
                    careRow(
                        systemImage: "scalemass",
                        title: "Weight log",
                        message: "Dated weights stay separate from the profile weight."
                    )
                }
                .accessibilityIdentifier("openWeightLog")
            }
        }
        .buttonStyle(.plain)
    }

    private func careRow(systemImage: String, title: String, message: String) -> some View {
        HStack(alignment: .center, spacing: NeoSpacing.md) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(NeoColor.warmBrown)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: NeoSpacing.xs) {
                Text(title)
                    .font(NeoFont.cardTitle)
                    .foregroundStyle(NeoColor.espresso)
                Text(message)
                    .font(NeoFont.caption)
                    .foregroundStyle(NeoColor.warmBrown)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: NeoSpacing.sm)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(NeoColor.warmBrown)
        }
        .padding(NeoSpacing.md)
        .frame(maxWidth: .infinity, minHeight: NeoSpacing.minTapTarget, alignment: .leading)
        .background(NeoColor.white)
        .clipShape(RoundedRectangle(cornerRadius: NeoSpacing.cardRadius, style: .continuous))
    }
}

@MainActor
@Observable
final class PawCheckViewModel {
    private(set) var pet: Pet
    private let wellness: any PetWellnessRepository

    var date = Date()
    var appetite: PawAppetite?
    var energy: PawEnergy?
    var mood: PawMood?
    var observations: [PawObservation] = []
    var note = ""
    private(set) var history: [PawCheck] = []
    private(set) var isSaving = false
    private(set) var formRevision = 0
    var errorMessage: String?
    var isEditing = false
    private var editingId: UUID?
    private var createdAt = Date()
    private var baselineAppetite: PawAppetite?
    private var baselineEnergy: PawEnergy?
    private var baselineMood: PawMood?
    private var baselineObservations: [PawObservation] = []
    private var baselineNote = ""
    private var loadGeneration = 0

    init(pet: Pet, wellness: any PetWellnessRepository, now: Date = .now) {
        self.pet = pet
        self.wellness = wellness
        self.date = now
    }

    var savedCheck: PawCheck? {
        PawCheckRules.sameDay(history, petId: pet.id, ownerId: pet.ownerId, day: date)
    }

    var showsSavedSummary: Bool {
        savedCheck != nil && !isEditing
    }

    var canSave: Bool {
        PawCheckRules.hasMeaningfulContent(
            appetite: appetite,
            energy: energy,
            mood: mood,
            observations: observations,
            note: note
        )
    }

    var isDirty: Bool {
        appetite != baselineAppetite
            || energy != baselineEnergy
            || mood != baselineMood
            || observations != baselineObservations
            || note != baselineNote
    }

    func load() async {
        loadGeneration += 1
        let generation = loadGeneration
        let pet = self.pet
        do {
            let loaded = try await wellness.pawChecks(petId: pet.id, ownerId: pet.ownerId)
            guard generation == loadGeneration, self.pet.id == pet.id else { return }
            history = loaded
            apply(PawCheckRules.sameDay(history, petId: pet.id, ownerId: pet.ownerId, day: date))
            errorMessage = nil
        } catch {
            guard generation == loadGeneration, self.pet.id == pet.id else { return }
            errorMessage = error.localizedDescription
        }
    }

    func select(date: Date) {
        self.date = date
        isEditing = false
        apply(PawCheckRules.sameDay(history, petId: pet.id, ownerId: pet.ownerId, day: date))
    }

    func beginEditing() {
        guard savedCheck != nil else { return }
        isEditing = true
    }

    func toggle(_ observation: PawObservation) {
        observations = PawCheckRules.observations(selecting: observation, in: observations)
    }

    /// Moves this open check-in to another pet owned by the same account and reloads that pet's day.
    func adopt(_ pet: Pet) async {
        guard pet.ownerId == self.pet.ownerId, pet.id != self.pet.id else { return }
        self.pet = pet
        editingId = nil
        isEditing = false
        await load()
    }

    func save() async {
        guard !isSaving else { return }
        guard canSave else {
            errorMessage = PawCheck.emptySaveMessage
            return
        }
        isSaving = true
        defer { isSaving = false }
        let pet = self.pet
        let now = Date()
        let check = PawCheck(
            id: editingId ?? UUID(),
            ownerId: pet.ownerId,
            petId: pet.id,
            observationDate: date,
            appetite: appetite,
            energy: energy,
            mood: mood,
            observations: observations,
            note: PawCheckRules.note(from: note),
            source: PawCheck.sourceOwnerReported,
            createdAt: createdAt,
            updatedAt: now
        )
        do {
            let saved = try await wellness.save(check, pet: pet)
            guard self.pet.id == pet.id else { return }
            editingId = saved.id
            createdAt = saved.createdAt
            history = try await wellness.pawChecks(petId: pet.id, ownerId: pet.ownerId)
            apply(PawCheckRules.sameDay(history, petId: pet.id, ownerId: pet.ownerId, day: date))
            isEditing = false
            errorMessage = nil
        } catch {
            guard self.pet.id == pet.id else { return }
            errorMessage = error.localizedDescription
        }
    }

    private func apply(_ check: PawCheck?) {
        editingId = check?.id
        createdAt = check?.createdAt ?? Date()
        appetite = check?.appetite
        energy = check?.energy
        mood = check?.mood
        observations = check?.observations ?? []
        note = check?.note ?? ""
        baselineAppetite = appetite
        baselineEnergy = energy
        baselineMood = mood
        baselineObservations = observations
        baselineNote = note
        formRevision += 1
    }
}

struct PawCheckSummaryCard: View {
    var check: PawCheck
    var showsEdit = false
    var edit: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: NeoSpacing.sm) {
            HStack(alignment: .center, spacing: NeoSpacing.sm) {
                Text(check.observationDate.formatted(date: .abbreviated, time: .omitted))
                    .font(NeoFont.body.weight(.semibold))
                    .foregroundStyle(NeoColor.espresso)
                Spacer(minLength: NeoSpacing.sm)
                Text("Completed")
                    .font(NeoFont.caption.weight(.semibold))
                    .foregroundStyle(NeoColor.espresso)
                    .padding(.horizontal, NeoSpacing.sm)
                    .frame(minHeight: 28)
                    .background(NeoColor.sage)
                    .clipShape(Capsule())
            }
            ForEach(PawCheckSummary.primaryAnswers(check)) { answer in
                HStack(spacing: NeoSpacing.sm) {
                    Image(systemName: answer.symbol)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(NeoColor.espresso)
                        .frame(width: 24, height: 24)
                        .accessibilityHidden(true)
                    Text(answer.label)
                        .font(NeoFont.body)
                        .foregroundStyle(NeoColor.warmBrown)
                    Spacer(minLength: NeoSpacing.sm)
                    Text(answer.value)
                        .font(NeoFont.body.weight(.semibold))
                        .foregroundStyle(NeoColor.espresso)
                        .multilineTextAlignment(.trailing)
                }
                .frame(minHeight: NeoSpacing.minTapTarget)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(answer.label), \(answer.value)")
            }
            if !check.observations.isEmpty {
                Text(check.observations.map(\.title).joined(separator: ", "))
                    .font(NeoFont.callout)
                    .foregroundStyle(NeoColor.espresso)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Observations, \(check.observations.map(\.title).joined(separator: ", "))")
            }
            if let note = check.note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
                Text(note)
                    .font(NeoFont.callout)
                    .foregroundStyle(NeoColor.warmBrown)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Note, \(note)")
            }
            if showsEdit, let edit {
                Button(editTitle, action: edit)
                    .buttonStyle(NeoSecondaryButtonStyle())
                    .accessibilityIdentifier("editPawCheck")
            }
        }
        .padding(NeoSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NeoColor.white)
        .clipShape(RoundedRectangle(cornerRadius: NeoSpacing.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: NeoSpacing.cardRadius, style: .continuous)
                .stroke(NeoColor.homeBorder, lineWidth: 1)
        )
        .shadow(color: NeoColor.black.opacity(0.06), radius: 8, y: 2)
        .accessibilityIdentifier("pawCheckSummary")
    }

    private var editTitle: String {
        Calendar.current.isDateInToday(check.observationDate) ? "Edit Today's Paw Check" : "Edit Paw Check"
    }
}

struct PawCheckView: View {
    var library: PetLibrary
    var editing: ProfileEditingDependencies
    @State private var viewModel: PawCheckViewModel
    @State private var unusualExpanded = false
    @State private var pendingPet: Pet?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(
        pet: Pet,
        library: PetLibrary,
        editing: ProfileEditingDependencies,
        wellness: any PetWellnessRepository,
        focusDate: Date? = nil
    ) {
        self.library = library
        self.editing = editing
        _viewModel = State(initialValue: PawCheckViewModel(pet: pet, wellness: wellness, now: focusDate ?? .now))
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        ScreenScaffold(background: NeoColor.homeBackground) {
            NeoPetSwitcher(
                library: library,
                media: editing.media,
                displayedPet: viewModel.pet,
                canSwitch: library.pets.count > 1,
                onSelect: choose,
                addPet: { addPetForm }
            )
            VStack(alignment: .leading, spacing: NeoSpacing.xs) {
                Text("How is \(viewModel.pet.name) today?")
                    .font(NeoFont.sectionTitle)
                    .foregroundStyle(NeoColor.espresso)
                    .fixedSize(horizontal: false, vertical: true)
                DatePicker(
                    "Date",
                    selection: Binding(
                        get: { viewModel.date },
                        set: { viewModel.select(date: $0) }
                    ),
                    displayedComponents: .date
                )
                .datePickerStyle(.compact)
                .labelsHidden()
                .tint(NeoColor.espresso)
                .accessibilityLabel("Check-in date")
            }
            if let saved = viewModel.savedCheck, viewModel.showsSavedSummary {
                PawCheckSummaryCard(check: saved, showsEdit: true) {
                    viewModel.beginEditing()
                }
            } else {
                questionnaire
            }
            InlineErrorText(message: viewModel.errorMessage)
            if !earlierChecks.isEmpty {
                VStack(alignment: .leading, spacing: NeoSpacing.sm) {
                    Text("Earlier check-ins")
                        .font(NeoFont.cardTitle)
                        .foregroundStyle(NeoColor.espresso)
                    ForEach(earlierChecks) { check in
                        Button {
                            viewModel.select(date: check.observationDate)
                        } label: {
                            PawCheckSummaryCard(check: check)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Owner-reported check-in \(check.observationDate.formatted(date: .abbreviated, time: .omitted))")
                    }
                }
            }
        }
        .navigationTitle("Paw Check")
        .navigationBarTitleDisplayMode(.inline)
        .task { await viewModel.load() }
        .onChange(of: viewModel.formRevision) { _, _ in
            if !viewModel.observations.isEmpty || !viewModel.note.isEmpty {
                unusualExpanded = true
            }
        }
        .confirmationDialog(
            "Switch pet?",
            isPresented: Binding(
                get: { pendingPet != nil },
                set: { if !$0 { pendingPet = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Switch to \(pendingPet?.name ?? "the other pet")") {
                guard let pet = pendingPet else { return }
                pendingPet = nil
                confirmSwitch(to: pet)
            }
            Button("Keep \(viewModel.pet.name)", role: .cancel) { pendingPet = nil }
        } message: {
            Text("This Paw Check stays with \(viewModel.pet.name) unless you switch. Switching opens \(pendingPet?.name ?? "the other pet")'s check-in and clears these answers.")
        }
    }

    private var addPetForm: some View {
        EditPetProfileView(
            ownerId: library.ownerId,
            pet: nil,
            editing: editing,
            library: library
        )
    }

    private var choiceColumns: [GridItem] {
        dynamicTypeSize.isAccessibilitySize
            ? [GridItem(.flexible())]
            : [GridItem(.adaptive(minimum: 148), spacing: NeoSpacing.sm)]
    }

    private func choose(_ pet: Pet) {
        guard pet.ownerId == viewModel.pet.ownerId, pet.id != viewModel.pet.id else { return }
        if viewModel.isDirty {
            pendingPet = pet
        } else {
            confirmSwitch(to: pet)
        }
    }

    private func confirmSwitch(to pet: Pet) {
        library.select(pet)
        Task { await viewModel.adopt(pet) }
    }

    private var earlierChecks: [PawCheck] {
        viewModel.history.filter { check in
            !Calendar.current.isDate(check.observationDate, inSameDayAs: viewModel.date)
        }
    }

    private var questionnaire: some View {
        VStack(alignment: .leading, spacing: NeoSpacing.lg) {
            choiceSection("Appetite", choices: PawAppetite.allCases, selected: viewModel.appetite) { choice in
                viewModel.appetite = viewModel.appetite == choice ? nil : choice
            }
            choiceSection("Energy", choices: PawEnergy.allCases, selected: viewModel.energy) { choice in
                viewModel.energy = viewModel.energy == choice ? nil : choice
            }
            choiceSection("Mood & behavior", choices: PawMood.allCases, selected: viewModel.mood) { choice in
                viewModel.mood = viewModel.mood == choice ? nil : choice
            }
            DisclosureGroup(isExpanded: $unusualExpanded) {
                LazyVGrid(columns: choiceColumns, spacing: NeoSpacing.sm) {
                    ForEach(PawObservation.allCases) { observation in
                        observationChip(observation)
                    }
                }
                .padding(.top, NeoSpacing.sm)
                if let guidance = PawCheckRules.guidance(for: viewModel.observations) {
                    Text(guidance.message)
                        .font(NeoFont.callout)
                        .foregroundStyle(NeoColor.espresso)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(NeoSpacing.md)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(NeoColor.subtleBeige)
                        .clipShape(RoundedRectangle(cornerRadius: NeoSpacing.controlRadius, style: .continuous))
                        .accessibilityLabel(guidance == .urgent ? "Urgent veterinary guidance" : "Veterinary guidance")
                }
                EditProfileTextField(
                    systemImage: "text.quote",
                    title: "Note",
                    text: Binding(
                        get: { viewModel.note },
                        set: { viewModel.note = $0 }
                    ),
                    axis: .vertical,
                    footer: "\(min(viewModel.note.count, PawCheck.noteLimit))/\(PawCheck.noteLimit)",
                    identifier: "pawCheckNote"
                )
            } label: {
                Text("Anything unusual?")
                    .font(NeoFont.cardTitle)
                    .foregroundStyle(NeoColor.espresso)
                    .frame(maxWidth: .infinity, minHeight: NeoSpacing.minTapTarget, alignment: .leading)
            }
            .tint(NeoColor.espresso)
            SavingForLabel(name: viewModel.pet.name)
            Button(viewModel.isSaving ? "Saving" : "Save Paw Check") {
                Task { await viewModel.save() }
            }
            .buttonStyle(NeoPrimaryButtonStyle())
            .disabled(viewModel.isSaving || !viewModel.canSave)
            .accessibilityIdentifier("savePawCheck")
            if !viewModel.canSave {
                Text(PawCheck.emptySaveMessage)
                    .font(NeoFont.caption)
                    .foregroundStyle(NeoColor.warmBrown)
            }
        }
    }

    private func choiceSection<Choice: Identifiable & Equatable & PawChoice>(
        _ title: String,
        choices: [Choice],
        selected: Choice?,
        choose: @escaping (Choice) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: NeoSpacing.sm) {
            Text(title)
                .font(NeoFont.caption.weight(.semibold))
                .foregroundStyle(NeoColor.warmBrown)
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: choiceColumns, spacing: NeoSpacing.sm) {
                ForEach(choices) { choice in
                    let isSelected = selected == choice
                    Button(choice.title) {
                        choose(choice)
                    }
                    .buttonStyle(.plain)
                    .font(NeoFont.caption.weight(.semibold))
                    .foregroundStyle(isSelected ? NeoColor.white : NeoColor.espresso)
                    .padding(.horizontal, NeoSpacing.sm)
                    .frame(maxWidth: .infinity, minHeight: NeoSpacing.minTapTarget)
                    .background(isSelected ? NeoColor.espresso : NeoColor.white)
                    .clipShape(Capsule())
                    .accessibilityLabel("\(title), \(choice.title)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }

    private func observationChip(_ observation: PawObservation) -> some View {
        let selected = viewModel.observations.contains(observation)
        return Button(observation.title) { viewModel.toggle(observation) }
            .buttonStyle(.plain)
            .font(NeoFont.caption.weight(.semibold))
            .foregroundStyle(selected ? NeoColor.white : NeoColor.espresso)
            .padding(.horizontal, NeoSpacing.md)
            .frame(maxWidth: .infinity, minHeight: NeoSpacing.minTapTarget)
            .background(selected ? NeoColor.espresso : NeoColor.white)
            .clipShape(Capsule())
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private protocol PawChoice {
    var title: String { get }
}

extension PawAppetite: PawChoice {}
extension PawEnergy: PawChoice {}
extension PawMood: PawChoice {}

@MainActor
@Observable
final class WeightTrackerViewModel {
    private(set) var pet: Pet
    private(set) var profileWeight: String
    private let wellness: any PetWellnessRepository

    private(set) var entries: [WeightEntry] = []
    var displayUnit: WeightUnit = .pounds
    var draftText = ""
    var draftUnit: WeightUnit = .pounds
    var draftDate = Date()
    var isEditing = false
    private var editingId: UUID?
    private var editingCreatedAt = Date()
    var errorMessage: String?
    private(set) var isSaving = false
    private var loadGeneration = 0

    var isDirty: Bool {
        !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    init(pet: Pet, wellness: any PetWellnessRepository, profileWeight: String) {
        self.pet = pet
        self.wellness = wellness
        self.profileWeight = profileWeight
        self.displayUnit = pet.weightUnit
        self.draftUnit = pet.weightUnit
    }

    var current: WeightEntry? { WeightLog.current(entries) }

    var chartPoints: [WeightChartPoint] { WeightLog.chart(entries, displayUnit: displayUnit) }

    func load() async {
        loadGeneration += 1
        let generation = loadGeneration
        let pet = self.pet
        do {
            let loaded = try await wellness.weightEntries(petId: pet.id, ownerId: pet.ownerId)
            guard generation == loadGeneration, self.pet.id == pet.id else { return }
            entries = loaded
            errorMessage = nil
        } catch {
            guard generation == loadGeneration, self.pet.id == pet.id else { return }
            errorMessage = error.localizedDescription
        }
    }

    /// Opens another pet's weight log without carrying this draft across.
    func adopt(_ pet: Pet) async {
        guard pet.ownerId == self.pet.ownerId, pet.id != self.pet.id else { return }
        self.pet = pet
        profileWeight = pet.weightLabel()
        displayUnit = pet.weightUnit
        beginNew()
        isEditing = false
        draftText = ""
        await load()
    }

    func beginNew() {
        editingId = nil
        editingCreatedAt = Date()
        draftText = ""
        draftUnit = displayUnit
        draftDate = Date()
        isEditing = true
        errorMessage = nil
    }

    func beginEdit(_ entry: WeightEntry) {
        editingId = entry.id
        editingCreatedAt = entry.createdAt
        draftText = entry.weightValue.formatted(.number.precision(.fractionLength(0...2)))
        draftUnit = entry.weightUnit
        draftDate = entry.measuredOn
        isEditing = true
        errorMessage = nil
    }

    func saveDraft() async {
        guard let value = WeightValidation.value(from: draftText) else {
            errorMessage = "Enter a weight greater than zero"
            return
        }
        isSaving = true
        defer { isSaving = false }
        let pet = self.pet
        let entry = WeightEntry(
            id: editingId ?? UUID(),
            ownerId: pet.ownerId,
            petId: pet.id,
            measuredOn: draftDate,
            weightValue: value,
            weightUnit: draftUnit,
            source: WeightEntry.sourceOwnerReported,
            createdAt: editingCreatedAt,
            updatedAt: Date()
        )
        do {
            _ = try await wellness.save(entry, pet: pet)
            guard self.pet.id == pet.id else { return }
            isEditing = false
            await load()
        } catch {
            guard self.pet.id == pet.id else { return }
            errorMessage = error.localizedDescription
        }
    }

    func delete(_ entry: WeightEntry) async {
        do {
            try await wellness.deleteWeight(id: entry.id, petId: pet.id, ownerId: pet.ownerId)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct WeightTrackerView: View {
    var library: PetLibrary
    var editing: ProfileEditingDependencies
    @State private var viewModel: WeightTrackerViewModel
    @State private var pendingPet: Pet?
    private var focusEntryID: UUID?

    init(
        pet: Pet,
        library: PetLibrary,
        editing: ProfileEditingDependencies,
        wellness: any PetWellnessRepository,
        profileWeight: String,
        focusEntryID: UUID? = nil
    ) {
        self.library = library
        self.editing = editing
        _viewModel = State(initialValue: WeightTrackerViewModel(pet: pet, wellness: wellness, profileWeight: profileWeight))
        self.focusEntryID = focusEntryID
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        ScreenScaffold {
            NeoPetSwitcher(
                library: library,
                media: editing.media,
                displayedPet: viewModel.pet,
                canSwitch: library.pets.count > 1,
                onSelect: choose,
                addPet: {
                    EditPetProfileView(
                        ownerId: library.ownerId,
                        pet: nil,
                        editing: editing,
                        library: library
                    )
                }
            )
            SavingForLabel(name: viewModel.pet.name)
            VStack(alignment: .leading, spacing: NeoSpacing.xs) {
                Text("Logged weight")
                    .font(NeoFont.caption.weight(.semibold))
                    .foregroundStyle(NeoColor.warmBrown)
                Text(viewModel.current?.label() ?? "No dated weight yet")
                    .font(NeoFont.sectionTitle)
                    .foregroundStyle(NeoColor.espresso)
                if viewModel.profileWeight != "—" && viewModel.profileWeight != PetProfileDisplay.missing {
                    Text("Profile weight, no measurement date: \(viewModel.profileWeight). It stays off this chart until you add a date.")
                        .font(NeoFont.caption)
                        .foregroundStyle(NeoColor.warmBrown)
                }
            }
            Picker("Chart unit", selection: $viewModel.displayUnit) {
                ForEach(WeightUnit.allCases) { unit in
                    Text(unit.rawValue).tag(unit)
                }
            }
            .pickerStyle(.segmented)
            if viewModel.chartPoints.count >= 2 {
                Chart(viewModel.chartPoints) { point in
                    LineMark(
                        x: .value("Date", point.measuredOn),
                        y: .value("Weight", point.value)
                    )
                    .foregroundStyle(NeoColor.warmBrown)
                    PointMark(
                        x: .value("Date", point.measuredOn),
                        y: .value("Weight", point.value)
                    )
                    .foregroundStyle(NeoColor.espresso)
                }
                .frame(height: 180)
                .accessibilityLabel("Weight over time")
            }
            Button("Add Weight") { viewModel.beginNew() }
                .buttonStyle(NeoPrimaryButtonStyle())
                .accessibilityIdentifier("addWeight")
            if viewModel.isEditing {
                EditProfileWeightField(
                    weightText: $viewModel.draftText,
                    unit: $viewModel.draftUnit,
                    error: nil
                )
                DatePicker("Measured on", selection: $viewModel.draftDate, displayedComponents: .date)
                    .tint(NeoColor.espresso)
                Button(viewModel.isSaving ? "Saving" : "Save weight") {
                    Task { await viewModel.saveDraft() }
                }
                .buttonStyle(NeoSecondaryButtonStyle())
                .disabled(viewModel.isSaving)
                .accessibilityIdentifier("saveWeight")
            }
            InlineErrorText(message: viewModel.errorMessage)
            ForEach(viewModel.entries) { entry in
                HStack {
                    VStack(alignment: .leading, spacing: NeoSpacing.xs) {
                        Text(entry.label())
                            .font(NeoFont.body)
                            .foregroundStyle(NeoColor.black)
                        Text(entry.measuredOn.formatted(date: .abbreviated, time: .omitted))
                            .font(NeoFont.caption)
                            .foregroundStyle(NeoColor.warmBrown)
                    }
                    Spacer()
                    Button("Edit") { viewModel.beginEdit(entry) }
                        .font(NeoFont.caption.weight(.semibold))
                        .foregroundStyle(NeoColor.espresso)
                    Button("Remove", role: .destructive) {
                        Task { await viewModel.delete(entry) }
                    }
                    .font(NeoFont.caption.weight(.semibold))
                    .foregroundStyle(NeoColor.destructive)
                }
                .frame(minHeight: NeoSpacing.minTapTarget)
            }
        }
        .navigationTitle("Weight")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.load()
            if let focusEntryID, let entry = viewModel.entries.first(where: { $0.id == focusEntryID }) {
                viewModel.beginEdit(entry)
            }
        }
        .confirmationDialog(
            "Switch pet?",
            isPresented: Binding(
                get: { pendingPet != nil },
                set: { if !$0 { pendingPet = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Switch to \(pendingPet?.name ?? "the other pet")") {
                guard let pet = pendingPet else { return }
                pendingPet = nil
                confirmSwitch(to: pet)
            }
            Button("Keep \(viewModel.pet.name)", role: .cancel) { pendingPet = nil }
        } message: {
            Text("This weight stays with \(viewModel.pet.name) unless you switch. Switching opens \(pendingPet?.name ?? "the other pet")'s weight log and clears this entry.")
        }
    }

    private func choose(_ pet: Pet) {
        guard pet.ownerId == viewModel.pet.ownerId, pet.id != viewModel.pet.id else { return }
        if viewModel.isDirty {
            pendingPet = pet
        } else {
            confirmSwitch(to: pet)
        }
    }

    private func confirmSwitch(to pet: Pet) {
        library.select(pet)
        Task { await viewModel.adopt(pet) }
    }
}
