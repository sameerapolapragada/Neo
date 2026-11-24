import PhotosUI
import SwiftUI

struct ProfileWeekCounts: Equatable {
    var pawChecks = 0
    var weightLogs = 0
    var reminders = 0

    var isEmpty: Bool { pawChecks == 0 && weightLogs == 0 && reminders == 0 }

    static func make(checks: [PawCheck], weights: [WeightEntry], now: Date = .now, calendar: Calendar = .current) -> ProfileWeekCounts {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else {
            return ProfileWeekCounts()
        }
        return ProfileWeekCounts(
            pawChecks: checks.filter { week.contains($0.observationDate) }.count,
            weightLogs: weights.filter { week.contains($0.measuredOn) }.count,
            reminders: 0
        )
    }
}

enum ProfileIdentityText {
    static func age(for pet: Pet, now: Date = .now, calendar: Calendar = .current) -> String {
        let line = PetProfileDetails.ageLine(for: pet, now: now, calendar: calendar)
        return line == "Not sure" ? "Age not provided" : line
    }

    static func sex(for pet: Pet) -> String {
        pet.sex == .unknown ? "Not specified" : pet.sex.title
    }

    static func weight(for pet: Pet) -> String {
        pet.weightValue == nil ? "Add weight" : pet.weightLabel()
    }

    static func breed(for pet: Pet) -> String {
        let line = PetProfileDetails.breedLine(for: pet)
        return line == "Not sure" ? "Breed not specified" : line
    }
}

struct ProfileIdentityCard: View {
    var pet: Pet
    var photoURL: URL?

    var body: some View {
        HStack(alignment: .center, spacing: NeoSpacing.md) {
            profilePhoto
            VStack(alignment: .leading, spacing: NeoSpacing.xs) {
                Text(pet.name)
                    .font(NeoFont.cardTitle)
                    .foregroundStyle(NeoColor.espresso)
                Text(ProfileIdentityText.age(for: pet))
                Text(ProfileIdentityText.sex(for: pet))
                Text(ProfileIdentityText.weight(for: pet))
                Text(ProfileIdentityText.breed(for: pet))
            }
            .font(NeoFont.callout)
            .foregroundStyle(NeoColor.warmBrown)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(NeoColor.caramel)
                .accessibilityHidden(true)
        }
        .padding(NeoSpacing.md)
        .background(NeoColor.white)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(NeoColor.homeBorder, lineWidth: 1)
        )
        .shadow(color: NeoColor.espresso.opacity(0.05), radius: 8, y: 3)
        .accessibilityElement(children: .contain)
    }

    private var profilePhoto: some View {
        Color.clear
            .frame(width: 108, height: 132)
            .overlay {
                if let photoURL {
                    AsyncImage(url: photoURL) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().scaledToFill()
                        default:
                            photoPlaceholder
                        }
                    }
                } else {
                    photoPlaceholder
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .accessibilityLabel(photoURL == nil ? "No photo for \(pet.name)" : "Photo of \(pet.name)")
    }

    private var photoPlaceholder: some View {
        ZStack {
            NeoColor.subtleBeige
            Image(systemName: "pawprint.fill")
                .font(.title)
                .foregroundStyle(NeoColor.warmBrown)
        }
    }
}

struct PetPhotoReplaceButton: View {
    var pet: Pet
    var editing: ProfileEditingDependencies
    var library: PetLibrary
    @State private var model: EditPetProfileViewModel?
    @State private var pickerItem: PhotosPickerItem?
    @State private var errorMessage: String?

    var body: some View {
        PhotosPicker(selection: $pickerItem, matching: .images) {
            Image(systemName: "camera.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(NeoColor.white)
                .frame(width: 36, height: 36)
                .background(NeoColor.espresso)
                .clipShape(Circle())
                .overlay(Circle().stroke(NeoColor.white, lineWidth: 2))
        }
        .accessibilityLabel("Change photo")
        .accessibilityIdentifier("changePetPhoto")
        .task(id: pet.id) {
            let next = EditPetProfileViewModel(
                ownerId: pet.ownerId,
                pet: pet,
                pets: editing.pets,
                uploader: editing.uploader,
                media: editing.media,
                library: library,
                storageCleanup: editing.storageCleanup
            )
            model = next
            await next.load()
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { await replacePhoto(with: item) }
        }
        .alert("Photo not saved", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func replacePhoto(with item: PhotosPickerItem) async {
        guard let model else { return }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                model.rejectUnreadablePhoto()
                errorMessage = model.photoError
                return
            }
            model.stagePhoto(data)
            if let photoError = model.photoError {
                errorMessage = photoError
                return
            }
            await model.save()
            errorMessage = model.serverError ?? model.photoError
            if model.didSave {
                let fresh = EditPetProfileViewModel(
                    ownerId: pet.ownerId,
                    pet: library.activePet ?? pet,
                    pets: editing.pets,
                    uploader: editing.uploader,
                    media: editing.media,
                    library: library,
                    storageCleanup: editing.storageCleanup
                )
                self.model = fresh
                await fresh.load()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct ProfileQuickActionCard: View {
    var title: String
    var symbol: String
    var fill: Color
    var available: Bool = true

    var body: some View {
        VStack(spacing: NeoSpacing.sm) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(NeoColor.espresso)
                .frame(width: 28, height: 28)
            Text(title)
                .font(NeoFont.caption.weight(.semibold))
                .foregroundStyle(NeoColor.espresso)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            if !available {
                Text("Soon")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(NeoColor.warmBrown)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 104)
        .padding(.vertical, NeoSpacing.sm)
        .padding(.horizontal, NeoSpacing.xs)
        .background(fill)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: NeoColor.espresso.opacity(0.05), radius: 6, y: 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(available ? title : "\(title), coming soon")
    }
}

struct ProfileWeekSummary: View {
    var counts: ProfileWeekCounts

    var body: some View {
        VStack(alignment: .leading, spacing: NeoSpacing.md) {
            HStack(spacing: NeoSpacing.sm) {
                metric(symbol: "heart.text.square", value: counts.pawChecks, label: counts.pawChecks == 1 ? "Paw Check" : "Paw Checks")
                metric(symbol: "scalemass", value: counts.weightLogs, label: counts.weightLogs == 1 ? "Weight Log" : "Weight Logs")
                metric(symbol: "calendar", value: counts.reminders, label: counts.reminders == 1 ? "Reminder" : "Reminders")
            }
            if counts.isEmpty {
                Text("Your week's activity will appear here.")
                    .font(NeoFont.caption)
                    .foregroundStyle(NeoColor.warmBrown)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(NeoSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NeoColor.white)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(NeoColor.homeBorder, lineWidth: 1)
        )
        .shadow(color: NeoColor.espresso.opacity(0.05), radius: 8, y: 3)
    }

    private func metric(symbol: String, value: Int, label: String) -> some View {
        VStack(alignment: .leading, spacing: NeoSpacing.xs) {
            Image(systemName: symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(NeoColor.caramel)
                .accessibilityHidden(true)
            Text("\(value)")
                .font(NeoFont.cardTitle)
                .foregroundStyle(NeoColor.espresso)
            Text(label)
                .font(NeoFont.caption)
                .foregroundStyle(NeoColor.warmBrown)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(value) \(label)")
    }
}

struct ProfileWeekDetailView: View {
    var pet: Pet
    var counts: ProfileWeekCounts
    var editing: ProfileEditingDependencies
    var library: PetLibrary

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NeoSpacing.lg) {
                ProfileWeekSummary(counts: counts)
                Text("Counts use this calendar week. Care reminders are not part of Neo yet, so that number stays at zero.")
                    .font(NeoFont.callout)
                    .foregroundStyle(NeoColor.warmBrown)
                    .fixedSize(horizontal: false, vertical: true)
                if let wellness = editing.wellness {
                    NavigationLink {
                        PawCheckView(pet: pet, library: library, editing: editing, wellness: wellness)
                    } label: {
                        Text("Open Paw Check")
                    }
                    .buttonStyle(NeoPrimaryButtonStyle())
                    NavigationLink {
                        WeightTrackerView(pet: pet, library: library, editing: editing, wellness: wellness, profileWeight: pet.weightLabel())
                    } label: {
                        Text("Open Weight Log")
                    }
                    .buttonStyle(NeoSecondaryButtonStyle())
                }
            }
            .padding(NeoSpacing.screenMargin)
        }
        .background(NeoColor.homeBackground.ignoresSafeArea())
        .navigationTitle("This Week")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ProfileManagementRow: View {
    var title: String
    var subtitle: String
    var symbol: String
    var tint: Color
    var available: Bool

    var body: some View {
        HStack(spacing: NeoSpacing.md) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(NeoColor.espresso)
                .frame(width: 40, height: 40)
                .background(tint)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: NeoSpacing.xs) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(NeoColor.espresso)
                Text(available ? subtitle : "Coming soon")
                    .font(NeoFont.caption)
                    .foregroundStyle(NeoColor.warmBrown)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: available ? "chevron.right" : "clock")
                .font(.caption.weight(.semibold))
                .foregroundStyle(NeoColor.caramel)
                .accessibilityHidden(true)
        }
        .padding(NeoSpacing.md)
        .background(NeoColor.white)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(NeoColor.homeBorder, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(available ? "\(title). \(subtitle)" : "\(title), coming soon")
    }
}

struct ProfileDecorativeIllustration: View {
    var body: some View {
        Canvas { context, size in
            var cloud = Path(ellipseIn: CGRect(x: size.width * 0.18, y: 8, width: 42, height: 16))
            cloud.addEllipse(in: CGRect(x: size.width * 0.68, y: 16, width: 34, height: 12))
            context.fill(cloud, with: .color(NeoColor.white.opacity(0.85)))

            var hill = Path()
            hill.move(to: CGPoint(x: 0, y: size.height * 0.62))
            hill.addQuadCurve(
                to: CGPoint(x: size.width, y: size.height * 0.58),
                control: CGPoint(x: size.width * 0.5, y: size.height * 0.28)
            )
            hill.addLine(to: CGPoint(x: size.width, y: size.height))
            hill.addLine(to: CGPoint(x: 0, y: size.height))
            hill.closeSubpath()
            context.fill(hill, with: .color(NeoColor.peach.opacity(0.9)))
        }
        .frame(height: 120)
        .overlay(alignment: .bottomLeading) {
            HStack(alignment: .bottom, spacing: 16) {
                Image(systemName: "dog.fill")
                    .font(.system(size: 28))
                Image(systemName: "cat.fill")
                    .font(.system(size: 20))
                Image(systemName: "leaf.fill")
                    .font(.caption2)
                Image(systemName: "heart.fill")
                    .font(.caption2)
            }
            .foregroundStyle(NeoColor.caramel.opacity(0.55))
            .padding(.leading, 24)
            .padding(.bottom, 16)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}
