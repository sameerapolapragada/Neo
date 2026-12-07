import SwiftUI

struct PetProfileView: View {
    var library: PetLibrary
    @Bindable var viewModel: PetProfileViewModel
    var editing: ProfileEditingDependencies
    var app: AppModel
    var board: MomentBoard
    var tabSelection: Binding<NeoSection>? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var weekCounts = ProfileWeekCounts()

    var body: some View {
        Group {
            switch viewModel.state {
            case .loading:
                ProgressView("Loading profile")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failed(let message):
                failed(message)
            case .empty:
                empty
            case .loaded:
                if let pet = library.activePet {
                    loaded(pet)
                } else {
                    empty
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(NeoColor.homeBackground.ignoresSafeArea())
        .neoTabBar(tabSelection)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .navigationBar)
        .task {
            await viewModel.load()
            await refreshWeek()
        }
        .onChange(of: library.activePet?.id) { _, _ in
            weekCounts = ProfileWeekCounts()
            viewModel.prepareForPetChange()
            Task {
                await viewModel.loadDetails()
                await refreshWeek()
            }
        }
        .onChange(of: library.activePet?.updatedAt) { _, _ in
            Task {
                await viewModel.loadDetails()
                await refreshWeek()
            }
        }
    }

    private func loaded(_ pet: Pet) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NeoSpacing.lg) {
                profileHeader(pet)
                identityCard(pet)
                quickActions(pet)
                weekSection(pet)
                managementRows
                ProfileDecorativeIllustration()

                if let statsError = viewModel.statsError {
                    VStack(alignment: .leading, spacing: NeoSpacing.sm) {
                        InlineErrorText(message: statsError)
                        Button("Retry") { Task { await viewModel.retry() } }
                            .buttonStyle(NeoSecondaryButtonStyle())
                    }
                }

                VStack(alignment: .leading, spacing: NeoSpacing.sm) {
                    InlineErrorText(message: viewModel.deleteError)
                    if viewModel.deleteError != nil {
                        Button("Try Again") { Task { await viewModel.performDelete() } }
                            .buttonStyle(NeoSecondaryButtonStyle())
                            .disabled(viewModel.isDeleting)
                            .accessibilityIdentifier("retryDeletePet")
                    }
                    Button("Delete Pet", role: .destructive) {
                        viewModel.requestDelete()
                    }
                    .buttonStyle(NeoDestructiveButtonStyle())
                    .disabled(viewModel.isDeleting)
                    .accessibilityIdentifier("deletePet")
                }
            }
            .padding(.horizontal, NeoSpacing.screenMargin)
            .padding(.bottom, NeoSpacing.xl)
        }
        .refreshable {
            await viewModel.load()
            await refreshWeek()
        }
        .overlay {
            if viewModel.isDeleting {
                ZStack {
                    NeoColor.cream.opacity(0.72)
                    ProgressView("Deleting pet")
                        .padding(NeoSpacing.lg)
                        .background(NeoColor.white)
                        .clipShape(RoundedRectangle(cornerRadius: NeoSpacing.cardRadius, style: .continuous))
                }
                .accessibilityIdentifier("deletingPet")
            }
        }
        .confirmationDialog(
            "Delete \(library.activePet?.name ?? "this pet")?",
            isPresented: Binding(
                get: { viewModel.isConfirmingDelete },
                set: { isPresented in
                    if !isPresented { viewModel.cancelDelete() }
                }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete Pet", role: .destructive) {
                Task { await viewModel.performDelete() }
            }
            Button("Cancel", role: .cancel) {
                viewModel.cancelDelete()
            }
        } message: {
            Text("This deletes the pet, memories, photos, check-ins, and weight history.")
        }
    }

    private func profileHeader(_ pet: Pet) -> some View {
        VStack(alignment: .leading, spacing: NeoSpacing.md) {
            NeoPetSwitcher(
                library: library,
                media: editing.media,
                displayedPet: pet,
                canSwitch: true,
                onSelect: { viewModel.select($0) },
                addPet: { editDestination(pet: nil) }
            )
            profileTitle(pet)
        }
    }

    private func profileTitle(_ pet: Pet) -> some View {
        HStack(alignment: .top, spacing: NeoSpacing.md) {
            VStack(alignment: .leading, spacing: NeoSpacing.xs) {
                Text("\(pet.name)'s Profile")
                    .font(NeoFont.displayName)
                    .foregroundStyle(NeoColor.espresso)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Manage \(pet.name)'s info, care, and preferences.")
                    .font(NeoFont.callout)
                    .foregroundStyle(NeoColor.espresso)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            NavigationLink {
                AccountSettingsView(app: app)
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(NeoColor.white)
                    .frame(width: NeoSpacing.minTapTarget, height: NeoSpacing.minTapTarget)
                    .background(NeoColor.espresso)
                    .clipShape(Circle())
            }
            .accessibilityLabel("Settings")
        }
    }

    private func identityCard(_ pet: Pet) -> some View {
        NavigationLink {
            editDestination(pet: pet)
        } label: {
            ProfileIdentityCard(pet: pet, photoURL: viewModel.photoURL)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("editProfile")
        .overlay(alignment: .bottomLeading) {
            PetPhotoReplaceButton(pet: pet, editing: editing, library: library)
                .padding(.leading, 84)
                .padding(.bottom, 16)
        }
        .overlay(alignment: .topTrailing) {
            Button {
                Task { await viewModel.toggleFavorite() }
            } label: {
                Image(systemName: pet.isFavorite ? "heart.fill" : "heart")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(NeoColor.espresso)
                    .frame(width: NeoSpacing.minTapTarget, height: NeoSpacing.minTapTarget)
                    .background(NeoColor.white.opacity(0.92))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .padding(.top, NeoSpacing.sm)
            .padding(.trailing, 40)
            .accessibilityLabel(pet.isFavorite ? "Remove \(pet.name) from favorites" : "Favorite \(pet.name)")
        }
    }

    private func quickActions(_ pet: Pet) -> some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: NeoSpacing.sm),
            count: dynamicTypeSize.isAccessibilitySize ? 2 : 4
        )
        return LazyVGrid(columns: columns, spacing: NeoSpacing.sm) {
            if let wellness = editing.wellness {
                NavigationLink {
                    PawCheckView(pet: pet, library: library, editing: editing, wellness: wellness)
                        .onDisappear { Task { await refreshWeek() } }
                } label: {
                    ProfileQuickActionCard(title: "Paw Check", symbol: "waveform.path.ecg", fill: NeoColor.sage)
                }
                .buttonStyle(.plain)
                NavigationLink {
                    WeightTrackerView(pet: pet, library: library, editing: editing, wellness: wellness, profileWeight: pet.weightLabel())
                        .onDisappear { Task { await refreshWeek() } }
                } label: {
                    ProfileQuickActionCard(title: "Log Weight", symbol: "scalemass", fill: NeoColor.peach)
                }
                .buttonStyle(.plain)
            }
            ProfileQuickActionCard(title: "Care Reminders", symbol: "calendar", fill: NeoColor.homeBackground, available: false)
            NavigationLink {
                CreatePetMomentView(
                    ownerId: pet.ownerId,
                    petId: pet.id,
                    editing: editing,
                    board: board,
                    library: library,
                    petName: pet.name
                )
            } label: {
                ProfileQuickActionCard(title: "Add Moment", symbol: "photo", fill: NeoColor.peach)
            }
            .buttonStyle(.plain)
        }
    }

    private func weekSection(_ pet: Pet) -> some View {
        VStack(alignment: .leading, spacing: NeoSpacing.sm) {
            HStack {
                Text("This Week")
                    .font(NeoFont.sectionTitle)
                    .foregroundStyle(NeoColor.espresso)
                Spacer()
                NavigationLink {
                    ProfileWeekDetailView(pet: pet, counts: weekCounts, editing: editing, library: library)
                } label: {
                    Text("View Details")
                        .font(NeoFont.callout.weight(.semibold))
                        .foregroundStyle(NeoColor.espresso)
                }
                .accessibilityLabel("View this week's details")
            }
            ProfileWeekSummary(counts: weekCounts)
        }
    }

    private var managementRows: some View {
        VStack(spacing: NeoSpacing.sm) {
            ProfileManagementRow(
                title: "Health & Care",
                subtitle: "Vaccines, medications, and health records",
                symbol: "cross.case",
                tint: NeoColor.sage,
                available: false
            )
            ProfileManagementRow(
                title: "Nutrition",
                subtitle: "Food, feeding schedule, and preferences",
                symbol: "fork.knife",
                tint: NeoColor.peach,
                available: false
            )
            NavigationLink {
                AccountSettingsView(app: app)
            } label: {
                ProfileManagementRow(
                    title: "Preferences",
                    subtitle: "Notifications and account",
                    symbol: "slider.horizontal.3",
                    tint: NeoColor.peach,
                    available: true
                )
            }
            .buttonStyle(.plain)
            ProfileManagementRow(
                title: "Pet Family",
                subtitle: "Manage family access and sharing",
                symbol: "person.2",
                tint: NeoColor.sage,
                available: false
            )
        }
    }

    private func refreshWeek() async {
        guard let pet = library.activePet, let wellness = editing.wellness else {
            weekCounts = ProfileWeekCounts()
            return
        }
        let requested = pet.id
        do {
            async let checks = wellness.pawChecks(petId: pet.id, ownerId: pet.ownerId)
            async let weights = wellness.weightEntries(petId: pet.id, ownerId: pet.ownerId)
            let counts = ProfileWeekCounts.make(checks: try await checks, weights: try await weights)
            guard library.activePet?.id == requested else { return }
            weekCounts = counts
        } catch {
            guard library.activePet?.id == requested else { return }
            weekCounts = ProfileWeekCounts()
        }
    }

    private func hero(_ pet: Pet) -> some View {
        ZStack(alignment: .topTrailing) {
            heroPhoto(pet)
            LinearGradient(
                colors: [NeoColor.black.opacity(0.38), NeoColor.black.opacity(0)],
                startPoint: .top,
                endPoint: .center
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            NavigationLink {
                editDestination(pet: pet)
            } label: {
                Image(systemName: "pencil")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(NeoColor.espresso)
                    .frame(width: NeoSpacing.minTapTarget, height: NeoSpacing.minTapTarget)
                    .background(NeoColor.white)
                    .clipShape(Circle())
                    .shadow(color: NeoColor.black.opacity(0.12), radius: 8, y: 3)
            }
            .padding(.top, NeoSpacing.md)
            .padding(.trailing, NeoSpacing.md)
            .accessibilityLabel("Edit profile")
            .accessibilityIdentifier("editProfile")
        }
    }

    private func heroPhoto(_ pet: Pet) -> some View {
        Color.clear
            .frame(height: 380)
            .frame(maxWidth: .infinity)
            .overlay {
                if let url = viewModel.photoURL {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().scaledToFill()
                        default:
                            heroPlaceholder
                        }
                    }
                } else {
                    heroPlaceholder
                }
            }
            .clipped()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(viewModel.photoURL == nil ? "No photo for \(pet.name)" : "Photo of \(pet.name)")
    }

    private var heroPlaceholder: some View {
        ZStack {
            NeoColor.subtleBeige
            Image(systemName: "pawprint.fill")
                .font(.system(size: 56))
                .foregroundStyle(NeoColor.warmBrown)
        }
    }

    @ViewBuilder
    private func quickStats(for pet: Pet) -> some View {
        let cards = Group {
            PetStatCard(systemImage: "photo", value: "\(viewModel.momentCount)", title: "Moments")
            PetStatCard(systemImage: "flag", value: "\(viewModel.milestoneCount)", title: "Milestones")
            PetStatCard(
                systemImage: "calendar",
                value: PetProfileDisplay.daysTogether(for: pet),
                title: "Days Together"
            )
        }
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: NeoSpacing.sm) { cards }
        } else {
            HStack(alignment: .top, spacing: NeoSpacing.sm) { cards }
        }
    }

    private var empty: some View {
        ScreenScaffold {
            NeoLogoMark(maxWidth: 200)
                .frame(maxWidth: .infinity)
            EmptyStateView(
                title: "Every great story starts with a friend.",
                message: "Add your pet to begin their journey with Neo Chronicles.",
                systemImage: "pawprint"
            )
            NavigationLink {
                editDestination(pet: nil)
            } label: {
                Text("Add Your First Pet")
            }
            .buttonStyle(NeoPrimaryButtonStyle())
            .accessibilityIdentifier("createPetProfile")
            NeoPublicLinks()
        }
    }

    private func failed(_ message: String) -> some View {
        ScreenScaffold {
            EmptyStateView(
                title: "Profile unavailable",
                message: message,
                systemImage: "wifi.exclamationmark"
            )
            Button("Retry") { Task { await viewModel.retry() } }
                .buttonStyle(NeoPrimaryButtonStyle())
                .accessibilityLabel("Retry loading profile")
            NeoPublicLinks()
        }
    }

    private func editDestination(pet: Pet?) -> some View {
        EditPetProfileView(
            ownerId: library.ownerId,
            pet: pet,
            editing: editing,
            library: library
        )
    }
}

private struct PetIdentityCard: View {
    var pet: Pet
    var onToggleFavorite: () -> Void

    var body: some View {
        NeoCard {
            HStack(alignment: .top, spacing: NeoSpacing.md) {
                VStack(alignment: .leading, spacing: NeoSpacing.xs) {
                    HStack(alignment: .firstTextBaseline, spacing: NeoSpacing.sm) {
                        Text(pet.name)
                            .font(NeoFont.displayName)
                            .foregroundStyle(NeoColor.black)
                            .fixedSize(horizontal: false, vertical: true)
                        Image(systemName: "pawprint.fill")
                            .font(.body)
                            .foregroundStyle(NeoColor.warmBrown)
                            .accessibilityHidden(true)
                    }
                    Text(pet.breed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? PetProfileDisplay.missing : pet.breed)
                        .font(NeoFont.callout)
                        .foregroundStyle(NeoColor.warmBrown)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)

                Button(action: onToggleFavorite) {
                    Image(systemName: pet.isFavorite ? "heart.fill" : "heart")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(pet.isFavorite ? NeoColor.espresso : NeoColor.warmBrown)
                        .frame(width: NeoSpacing.minTapTarget, height: NeoSpacing.minTapTarget)
                        .background(NeoColor.subtleBeige)
                        .clipShape(Circle())
                }
                .accessibilityLabel(pet.isFavorite ? "Remove \(pet.name) from favorites" : "Favorite \(pet.name)")
            }
        }
    }
}

#if DEBUG
#Preview("Sample pet") {
    PetProfileSamplePreview(kind: .filled)
}

#Preview("Sample empty profile") {
    PetProfileSamplePreview(kind: .empty)
}

private struct PetProfileSamplePreview: View {
    enum Kind {
        case filled
        case empty
    }

    var kind: Kind
    @State private var library: PetLibrary?
    @State private var viewModel: PetProfileViewModel?
    @State private var editing: ProfileEditingDependencies?

    var body: some View {
        NavigationStack {
            if let library, let viewModel, let editing {
                PetProfileView(
                    library: library,
                    viewModel: viewModel,
                    editing: editing,
                    app: AppModel(dependencies: nil, configurationState: .missing),
                    board: MomentBoard()
                )
            } else {
                ProgressView("Loading sample data")
            }
        }
        .task {
            let sample = await PetProfileSampleFactory.make(kind: kind)
            library = sample.library
            viewModel = sample.viewModel
            editing = sample.editing
        }
    }
}

@MainActor
private enum PetProfileSampleFactory {
    static func make(kind: PetProfileSamplePreview.Kind) async -> (
        library: PetLibrary,
        viewModel: PetProfileViewModel,
        editing: ProfileEditingDependencies
    ) {
        let owner = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!
        let pets = InMemoryPetRepository()
        let moments = InMemoryMomentRepository()
        let memories = InMemoryMemoryRepository()
        let mediaStore = InMemoryMediaStore()
        if kind == .filled {
            let now = Date(timeIntervalSince1970: 1_762_000_000)
            let pet = Pet(
                id: UUID(uuidString: "00000000-0000-0000-0000-0000000000B1")!,
                ownerId: owner,
                name: "Milo (sample)",
                species: .dog,
                breed: "Sample mix",
                birthday: now.addingTimeInterval(-86_400 * 800),
                gender: .male,
                adoptionDate: now.addingTimeInterval(-86_400 * 120),
                weightValue: 28,
                weightUnit: .pounds,
                microchipId: nil,
                photoPath: nil,
                bio: "Sample data for the profile preview.",
                favoriteToy: "Sample rope",
                isFavorite: true,
                createdAt: now,
                updatedAt: now
            )
            _ = try? await pets.upsert(pet)
            _ = try? await moments.upsert(
                PetMoment(
                    id: UUID(),
                    ownerId: owner,
                    petId: pet.id,
                    title: "Sample moment",
                    caption: "Sample data for the profile preview.",
                    category: .daily,
                    momentDate: now,
                    isFavorite: false,
                    media: [],
                    createdAt: now,
                    updatedAt: now
                )
            )
            _ = try? await memories.upsert(
                Memory(
                    id: UUID(),
                    ownerId: owner,
                    petId: pet.id,
                    title: "Sample milestone",
                    notes: "Sample data only.",
                    category: .memory,
                    sentiment: nil,
                    photoPath: nil,
                    occurredAt: now,
                    createdAt: now,
                    updatedAt: now
                )
            )
        }
        let library = PetLibrary(ownerId: owner, repository: pets, selection: InMemoryActivePetStore())
        let editing = ProfileEditingDependencies(
            pets: pets,
            uploader: mediaStore,
            media: SignedMediaURLCache(signer: mediaStore),
            moments: moments,
            memories: memories
        )
        let viewModel = PetProfileViewModel(
            library: library,
            moments: moments,
            media: editing.media,
            pets: pets,
            board: MomentBoard(),
            petDeletion: PetDeletionService(
                pets: pets,
                moments: moments,
                uploader: mediaStore,
                removePet: { id, owner in
                    try await pets.deleteOwned(id: id, ownerId: owner)
                }
            )
        )
        return (library, viewModel, editing)
    }
}
#endif
