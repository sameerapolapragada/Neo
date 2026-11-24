import SwiftUI

struct SavingForLabel: View {
    var name: String

    var body: some View {
        Text("Saving for \(name)")
            .font(NeoFont.caption.weight(.semibold))
            .foregroundStyle(NeoColor.warmBrown)
            .accessibilityLabel("Saving for \(name)")
    }
}

struct PetAvatarView: View {
    var name: String
    var url: URL?
    var diameter: CGFloat = 36

    var body: some View {
        Group {
            if let url {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        initials
                    }
                }
            } else {
                initials
            }
        }
        .frame(width: diameter, height: diameter)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    private var initials: some View {
        Text(monogram)
            .font(.caption.weight(.semibold))
            .foregroundStyle(NeoColor.espresso)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(NeoColor.peach)
    }

    private var monogram: String {
        let letter = name.trimmingCharacters(in: .whitespacesAndNewlines).first
        return letter.map { String($0).uppercased() } ?? "•"
    }
}

struct NeoPetSwitcher<AddPet: View>: View {
    var library: PetLibrary
    var media: (any MediaURLResolving)?
    var displayedPet: Pet? = nil
    var canSwitch: Bool
    var onSelect: (Pet) -> Void
    @ViewBuilder var addPet: () -> AddPet

    @State private var showingPets = false
    @State private var avatarURLs: [UUID: URL] = [:]
    @State private var avatarLoad = 0

    private var shown: Pet? { displayedPet ?? library.activePet }

    private var opensSheet: Bool { canSwitch && library.pets.count > 1 }

    var body: some View {
        Group {
            if library.pets.isEmpty {
                NavigationLink(destination: addPet) {
                    Text("Add Your First Pet")
                }
                .buttonStyle(NeoPrimaryButtonStyle())
                .accessibilityIdentifier("addFirstPet")
            } else if let shown {
                pill(shown)
            }
        }
        .task(id: library.pets.map(\.id)) {
            await loadAvatars()
        }
        .sheet(isPresented: $showingPets) {
            petSheet
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private func pill(_ pet: Pet) -> some View {
        let content = HStack(spacing: NeoSpacing.sm) {
            PetAvatarView(name: pet.name, url: avatarURLs[pet.id])
            VStack(alignment: .leading, spacing: 0) {
                Text(pet.name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(NeoColor.espresso)
                    .lineLimit(1)
                Text(pet.species.rawValue)
                    .font(NeoFont.caption)
                    .foregroundStyle(NeoColor.warmBrown)
                    .lineLimit(1)
            }
            if opensSheet {
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(NeoColor.espresso)
                    .accessibilityHidden(true)
            }
        }
        .padding(.leading, NeoSpacing.xs)
        .padding(.trailing, NeoSpacing.md)
        .frame(minHeight: NeoSpacing.minTapTarget)
        .background(NeoColor.white)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(NeoColor.homeBorder, lineWidth: 1))

        return Group {
            if opensSheet {
                Button {
                    showingPets = true
                } label: {
                    content
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(pet.name), \(pet.species.rawValue). Switch pet")
                .accessibilityIdentifier("petSwitcher")
            } else {
                content
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(pet.name), \(pet.species.rawValue). Selected pet")
                    .accessibilityIdentifier("selectedPet")
            }
        }
    }

    private var petSheet: some View {
        NavigationStack {
            List {
                ForEach(library.pets) { pet in
                    Button {
                        showingPets = false
                        onSelect(pet)
                    } label: {
                        HStack(spacing: NeoSpacing.md) {
                            PetAvatarView(name: pet.name, url: avatarURLs[pet.id], diameter: 44)
                            VStack(alignment: .leading, spacing: NeoSpacing.xs) {
                                Text(pet.name)
                                    .font(NeoFont.cardTitle)
                                    .foregroundStyle(NeoColor.espresso)
                                Text(pet.species.rawValue)
                                    .font(NeoFont.caption)
                                    .foregroundStyle(NeoColor.warmBrown)
                            }
                            Spacer(minLength: NeoSpacing.sm)
                            if pet.id == shown?.id {
                                Image(systemName: "checkmark")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(NeoColor.espresso)
                                    .accessibilityLabel("Selected")
                            }
                        }
                        .frame(minHeight: NeoSpacing.minTapTarget)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(pet.name), \(pet.species.rawValue)")
                }
                NavigationLink(destination: addPet) {
                    Label("Add Another Pet", systemImage: "plus")
                        .font(NeoFont.body.weight(.semibold))
                        .foregroundStyle(NeoColor.espresso)
                        .frame(minHeight: NeoSpacing.minTapTarget)
                }
                .accessibilityIdentifier("addAnotherPet")
            }
            .navigationTitle("Your pets")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func loadAvatars() async {
        avatarLoad += 1
        let token = avatarLoad
        guard let media else {
            avatarURLs = [:]
            return
        }
        var next: [UUID: URL] = [:]
        for pet in library.pets {
            if token != avatarLoad { return }
            if let url = await media.displayURL(for: pet.photoPath) {
                next[pet.id] = url
            }
        }
        guard token == avatarLoad else { return }
        avatarURLs = next
    }
}
