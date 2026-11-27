import PhotosUI
import SwiftUI

struct EditPetProfileView: View {
    @State private var viewModel: EditPetProfileViewModel
    @State private var pickerItem: PhotosPickerItem?
    @State private var confirmingCancel = false
    private var onCancel: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    init(
        ownerId: UUID,
        pet: Pet?,
        editing: ProfileEditingDependencies,
        library: PetLibrary,
        onCancel: (() -> Void)? = nil
    ) {
        self.onCancel = onCancel
        _viewModel = State(
            initialValue: EditPetProfileViewModel(
                ownerId: ownerId,
                pet: pet,
                pets: editing.pets,
                uploader: editing.uploader,
                media: editing.media,
                library: library,
                storageCleanup: editing.storageCleanup
            )
        )
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        ScreenScaffold(background: viewModel.isNew ? NeoColor.homeBackground : NeoColor.cream) {
            EditProfilePortrait(
                imageData: viewModel.photoJPEG,
                remoteURL: viewModel.existingPhotoURL,
                pickerItem: $pickerItem
            )
            InlineErrorText(message: viewModel.photoError)

            EditProfileTextField(
                systemImage: "pencil",
                title: "Name",
                text: $viewModel.name,
                error: viewModel.validationErrors[.name],
                identifier: "petName"
            )
            EditProfilePickerField(
                systemImage: "pawprint",
                title: "Species",
                selection: $viewModel.species,
                error: viewModel.validationErrors[.species],
                identifier: "petSpecies"
            ) {
                Text("Select").tag(Optional<Species>.none)
                ForEach(viewModel.speciesChoices) { species in
                    Text(species.rawValue).tag(Optional(species))
                }
            }
            EditProfileTextField(
                systemImage: "tag",
                title: "Breed",
                text: $viewModel.breed,
                identifier: "petBreed"
            )
            EditProfilePickerField(
                systemImage: "pawprint",
                title: "Breed identification",
                selection: $viewModel.breedIdentity,
                identifier: "petBreedIdentity"
            ) {
                ForEach(BreedIdentity.allCases) { identity in
                    Text(identity.title).tag(identity)
                }
            }
            EditProfilePickerField(
                systemImage: "person",
                title: "Sex",
                selection: $viewModel.sex,
                identifier: "petSex"
            ) {
                ForEach(PetSex.allCases) { sex in
                    Text(sex.title).tag(sex)
                }
            }
            EditProfilePickerField(
                systemImage: "heart",
                title: "Spayed or neutered",
                selection: $viewModel.reproductiveStatus,
                identifier: "petReproductiveStatus"
            ) {
                ForEach(ReproductiveStatus.allCases) { status in
                    Text(status.title).tag(status)
                }
            }
            EditProfilePickerField(
                systemImage: "ruler",
                title: "Size",
                selection: $viewModel.sizeCategory,
                identifier: "petSize"
            ) {
                ForEach(PetSize.allCases) { size in
                    Text(size.title).tag(size)
                }
            }
            EditProfilePickerField(
                systemImage: "gift",
                title: "Age",
                selection: $viewModel.ageStatus,
                identifier: "petAgeStatus"
            ) {
                ForEach(AgeStatus.allCases) { status in
                    Text(status.title).tag(status)
                }
            }
            .onChange(of: viewModel.ageStatus) { _, status in
                viewModel.hasBirthday = status == .known
            }
            if viewModel.ageStatus == .known {
                DatePicker("Birthday", selection: $viewModel.birthday, displayedComponents: .date)
                    .datePickerStyle(.compact)
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("petBirthday")
            }
            if viewModel.ageStatus == .approximate {
                EditProfileTextField(
                    systemImage: "clock",
                    title: "Approximate age",
                    text: $viewModel.approximateAge,
                    error: viewModel.approximateAgeIssue,
                    footer: "For example, about 3 years",
                    identifier: "petApproximateAge"
                )
            }
            Text("Leave anything you are not sure about.")
                .font(NeoFont.caption)
                .foregroundStyle(NeoColor.warmBrown)
            EditProfileDateField(
                systemImage: "house",
                title: "Adoption date",
                isSet: $viewModel.hasAdoptionDate,
                date: $viewModel.adoptionDate
            )
            EditProfileWeightField(
                weightText: $viewModel.weightText,
                unit: $viewModel.weightUnit,
                error: viewModel.validationErrors[.weight]
            )
            EditProfileTextField(
                systemImage: "star",
                title: "Favorite toy",
                text: $viewModel.favoriteToy,
                identifier: "petFavoriteToy"
            )
            EditProfileTextField(
                systemImage: "text.quote",
                title: "Personality",
                text: $viewModel.personality,
                error: viewModel.validationErrors[.personality],
                axis: .vertical,
                footer: "\(viewModel.personalityCount)/\(PetValidation.personalityLimit)",
                footerIsError: viewModel.personalityCount > PetValidation.personalityLimit,
                identifier: "petPersonality"
            )
            InlineErrorText(message: viewModel.serverError)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if viewModel.isNew {
                creationHeader
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if viewModel.isNew {
                creationAction
            }
        }
        .navigationTitle(viewModel.isNew ? "Add Pet" : "Edit Profile")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(viewModel.isNew ? .hidden : .visible, for: .navigationBar)
        .toolbarBackground(NeoColor.cream, for: .navigationBar)
        .toolbar {
            if !viewModel.isNew {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: requestCancel)
                        .foregroundStyle(NeoColor.espresso)
                        .accessibilityIdentifier("cancelPetProfile")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task { await viewModel.save() }
                    } label: {
                        Text(viewModel.isSaving ? "Saving…" : "Save")
                            .font(NeoFont.button)
                    }
                    .foregroundStyle(NeoColor.espresso)
                    .disabled(viewModel.isSaving || !viewModel.canSubmitProfile)
                    .accessibilityIdentifier("savePetProfile")
                    .accessibilityLabel(viewModel.isSaving ? "Saving" : "Save")
                    .accessibilityHint(viewModel.isSaving ? "Saving" : "Saves the profile")
                }
            }
        }
        .confirmationDialog(
            "Discard changes?",
            isPresented: $confirmingCancel,
            titleVisibility: .visible
        ) {
            Button("Discard Changes", role: .destructive) { close() }
            Button("Keep Editing", role: .cancel) {}
        } message: {
            Text("Your edits to this profile will not be saved.")
        }
        .task { await viewModel.load() }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { await loadPhoto(from: item) }
        }
        .onChange(of: viewModel.didSave) { _, saved in
            guard saved, !viewModel.libraryShowsFirstPetWelcome else { return }
            dismiss()
        }
    }

    private var creationHeader: some View {
        HStack(spacing: NeoSpacing.sm) {
            Button(action: leaveCreation) {
                HStack(spacing: NeoSpacing.xs) {
                    Image(systemName: "chevron.left")
                        .font(.body.weight(.semibold))
                    Text(onCancel == nil ? "Cancel" : "Back")
                        .font(NeoFont.button)
                }
                .foregroundStyle(NeoColor.espresso)
                .frame(minHeight: NeoSpacing.minTapTarget)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier(onCancel == nil ? "cancelPetProfile" : "backPetProfile")
            .accessibilityLabel(onCancel == nil ? "Cancel" : "Back")
            Spacer(minLength: NeoSpacing.sm)
            Text("Add Pet")
                .font(NeoFont.cardTitle)
                .foregroundStyle(NeoColor.espresso)
                .lineLimit(1)
            Spacer(minLength: NeoSpacing.sm)
            HStack(spacing: NeoSpacing.xs) {
                Image(systemName: "chevron.left")
                Text(onCancel == nil ? "Cancel" : "Back")
            }
            .font(NeoFont.button)
            .hidden()
            .accessibilityHidden(true)
        }
        .padding(.horizontal, NeoSpacing.screenMargin)
        .background(NeoColor.homeBackground)
    }

    private var creationAction: some View {
        VStack(alignment: .leading, spacing: NeoSpacing.sm) {
            if !viewModel.requirementMessages.isEmpty {
                Text(viewModel.requirementMessages.joined(separator: "\n"))
                    .font(NeoFont.caption)
                    .foregroundStyle(NeoColor.destructive)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("petProfileRequirements")
            }
            Button {
                Task { await viewModel.save() }
            } label: {
                HStack(spacing: NeoSpacing.sm) {
                    if viewModel.isSaving {
                        ProgressView()
                            .controlSize(.small)
                            .tint(NeoColor.white)
                    }
                    Text(viewModel.isSaving ? "Saving" : "Create Pet Profile")
                        .multilineTextAlignment(.center)
                }
            }
            .buttonStyle(NeoPrimaryButtonStyle())
            .disabled(viewModel.isSaving || !viewModel.canSubmitProfile)
            .opacity(!viewModel.canSubmitProfile && !viewModel.isSaving ? 0.45 : 1)
            .accessibilityIdentifier("createPetProfile")
            .accessibilityLabel(viewModel.isSaving ? "Saving" : "Create Pet Profile")
            .accessibilityHint(
                viewModel.canSubmitProfile
                    ? "Saves the pet profile"
                    : viewModel.requirementMessages.joined(separator: ". ")
            )
        }
        .padding(.horizontal, NeoSpacing.screenMargin)
        .padding(.top, NeoSpacing.sm)
        .padding(.bottom, NeoSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NeoColor.homeBackground)
    }

    /// Onboarding keeps the draft and returns to the previous page. Other creation screens confirm before discarding.
    private func leaveCreation() {
        if let onCancel {
            onCancel()
        } else {
            requestCancel()
        }
    }

    private func requestCancel() {
        if viewModel.hasUnsavedChanges {
            confirmingCancel = true
        } else {
            close()
        }
    }

    private func close() {
        if let onCancel {
            onCancel()
        } else {
            dismiss()
        }
    }

    private func loadPhoto(from item: PhotosPickerItem) async {
        do {
            if let data = try await item.loadTransferable(type: Data.self) {
                viewModel.stagePhoto(data)
            } else {
                viewModel.rejectUnreadablePhoto()
            }
        } catch {
            viewModel.rejectUnreadablePhoto()
        }
    }
}
