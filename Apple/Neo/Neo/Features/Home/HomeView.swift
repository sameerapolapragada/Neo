import SwiftUI

private enum HomeRoute: Hashable {
    case createPet
    case pawCheck
    case needPet(String)
}

struct HomeView: View {
    var library: PetLibrary
    var editing: ProfileEditingDependencies
    @Binding var section: NeoSection
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: NeoSpacing.lg) {
                    branding
                    NeoPetSwitcher(
                        library: library,
                        media: editing.media,
                        canSwitch: true,
                        onSelect: { library.select($0) },
                        addPet: { createPetForm }
                    )
                    hero
                    if !library.pets.isEmpty {
                        addPetButton
                    }
                    featureGrid
                    HomeLandscape()
                        .padding(.top, NeoSpacing.sm)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, NeoSpacing.screenMargin)
                .padding(.top, NeoSpacing.md)
                .padding(.bottom, NeoSpacing.lg)
            }
            .neoTabBar($section)
            .background(NeoColor.homeBackground.ignoresSafeArea())
            .navigationDestination(for: HomeRoute.self) { route in
                destination(route)
            }
        }
    }

    private var branding: some View {
        HStack(alignment: .center, spacing: NeoSpacing.sm) {
            NeoMark()
            VStack(alignment: .leading, spacing: 0) {
                Text("Neo")
                    .font(.system(size: 34, weight: .semibold, design: .serif))
                    .foregroundStyle(NeoColor.espresso)
                Text("Chronicles")
                    .font(NeoFont.callout.weight(.semibold))
                    .foregroundStyle(NeoColor.caramel)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Neo Chronicles")
            Spacer(minLength: NeoSpacing.sm)
            Button {
                section = .moments
            } label: {
                Image(systemName: "bell")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(NeoColor.espresso)
                    .frame(width: NeoSpacing.minTapTarget, height: NeoSpacing.minTapTarget)
            }
            .accessibilityLabel("Notifications")
        }
    }

    private var hero: some View {
        HStack(alignment: .center, spacing: NeoSpacing.sm) {
            VStack(alignment: .leading, spacing: NeoSpacing.sm) {
                Text("Your Pet's Life, Together")
                    .font(.system(.title, design: .serif).weight(.semibold))
                    .foregroundStyle(NeoColor.espresso)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Capture memories, keep them healthy, and follow their journey—all in one place.")
                    .font(NeoFont.callout)
                    .foregroundStyle(NeoColor.warmBrown)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Image("HomeHero")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 168)
                .accessibilityLabel("A happy Golden Retriever")
        }
        .padding(NeoSpacing.md)
        .background(NeoColor.white.opacity(0.45))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var addPetButton: some View {
        Button {
            path.append(HomeRoute.createPet)
        } label: {
            Text(library.pets.isEmpty ? "+ Add Your First Pet" : "+ Add Your Pet")
        }
        .buttonStyle(NeoPrimaryButtonStyle())
        .accessibilityLabel("Add your pet")
    }

    private var featureGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: NeoSpacing.sm), GridItem(.flexible(), spacing: NeoSpacing.sm)], spacing: NeoSpacing.sm) {
            HomeFeatureCard(
                systemImage: "heart.text.square",
                title: "Paw Check",
                subtitle: "Quick wellness check-in",
                fill: NeoColor.sage
            ) {
                openPawCheck()
            }
            HomeFeatureCard(
                systemImage: "photo",
                title: "Moments",
                subtitle: "Save everyday joys and memories",
                fill: NeoColor.white
            ) {
                section = .moments
            }
            HomeFeatureCard(
                systemImage: "point.topleft.down.curvedto.point.bottomright.up",
                title: "Timeline",
                subtitle: "Follow their complete journey",
                fill: NeoColor.white
            ) {
                section = .timeline
            }
            HomeFeatureCard(
                systemImage: "person.crop.circle",
                title: "Profile",
                subtitle: "Manage their info and care",
                fill: NeoColor.white
            ) {
                section = .profile
            }
        }
    }

    private var createPetForm: some View {
        EditPetProfileView(
            ownerId: library.ownerId,
            pet: nil,
            editing: editing,
            library: library
        )
    }

    private func openPawCheck() {
        if library.activePet == nil || editing.wellness == nil {
            path.append(HomeRoute.needPet("Paw Check is saved for a pet. Add a profile first, then you can record how they are feeling."))
        } else {
            path.append(HomeRoute.pawCheck)
        }
    }

    @ViewBuilder
    private func destination(_ route: HomeRoute) -> some View {
        switch route {
        case .createPet:
            createPetForm
        case .pawCheck:
            if let pet = library.activePet, let wellness = editing.wellness {
                PawCheckView(pet: pet, library: library, editing: editing, wellness: wellness)
            } else {
                HomeNeedPetView(
                    message: "Paw Check is saved for a pet. Add a profile first, then you can record how they are feeling.",
                    editing: editing,
                    library: library
                )
            }
        case .needPet(let message):
            HomeNeedPetView(message: message, editing: editing, library: library)
        }
    }
}

private struct HomeCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

struct HomeFeatureCard: View {
    var systemImage: String
    var title: String
    var subtitle: String
    var fill: Color
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: NeoSpacing.sm) {
                Image(systemName: systemImage)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(NeoColor.espresso)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(NeoColor.espresso)
                    .multilineTextAlignment(.leading)
                Text(subtitle)
                    .font(NeoFont.caption)
                    .foregroundStyle(NeoColor.warmBrown)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
            .padding(NeoSpacing.md)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(NeoColor.homeBorder, lineWidth: 1)
            )
            .shadow(color: NeoColor.espresso.opacity(0.05), radius: 8, y: 3)
        }
        .buttonStyle(HomeCardButtonStyle())
        .accessibilityLabel("\(title). \(subtitle)")
    }
}

private struct HomeNeedPetView: View {
    var message: String
    var editing: ProfileEditingDependencies
    var library: PetLibrary

    var body: some View {
        ScreenScaffold {
            EmptyStateView(
                title: "Add a pet first",
                message: message,
                systemImage: "pawprint"
            )
            NavigationLink {
                EditPetProfileView(
                    ownerId: library.ownerId,
                    pet: nil,
                    editing: editing,
                    library: library
                )
            } label: {
                Text("Create Pet Profile")
            }
            .buttonStyle(NeoPrimaryButtonStyle())
        }
        .navigationTitle("Paw Check")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Decorative hills, clouds, and pet silhouettes. Not interactive.
private struct HomeLandscape: View {
    var body: some View {
        Canvas { context, size in
            let cream = GraphicsContext.Shading.color(NeoColor.homeBackground)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: cream)

            var cloud = Path(ellipseIn: CGRect(x: size.width * 0.12, y: 18, width: 46, height: 18))
            cloud.addEllipse(in: CGRect(x: size.width * 0.62, y: 28, width: 36, height: 14))
            context.fill(cloud, with: .color(NeoColor.white.opacity(0.9)))

            var farHill = Path()
            farHill.move(to: CGPoint(x: 0, y: size.height * 0.72))
            farHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.68), control: CGPoint(x: size.width * 0.5, y: size.height * 0.38))
            farHill.addLine(to: CGPoint(x: size.width, y: size.height))
            farHill.addLine(to: CGPoint(x: 0, y: size.height))
            farHill.closeSubpath()
            context.fill(farHill, with: .color(NeoColor.sage.opacity(0.85)))

            var nearHill = Path()
            nearHill.move(to: CGPoint(x: 0, y: size.height * 0.82))
            nearHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.78), control: CGPoint(x: size.width * 0.45, y: size.height * 0.58))
            nearHill.addLine(to: CGPoint(x: size.width, y: size.height))
            nearHill.addLine(to: CGPoint(x: 0, y: size.height))
            nearHill.closeSubpath()
            context.fill(nearHill, with: .color(NeoColor.caramel.opacity(0.28)))
        }
        .frame(height: 168)
        .overlay(alignment: .bottomLeading) {
            HStack(alignment: .bottom, spacing: 18) {
                Image(systemName: "dog.fill")
                    .font(.system(size: 42))
                    .foregroundStyle(NeoColor.espresso.opacity(0.55))
                Image(systemName: "cat.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(NeoColor.espresso.opacity(0.45))
                Image(systemName: "leaf.fill")
                    .font(.footnote)
                    .foregroundStyle(NeoColor.caramel)
                Image(systemName: "heart.fill")
                    .font(.caption)
                    .foregroundStyle(NeoColor.caramel.opacity(0.8))
            }
            .padding(.leading, 28)
            .padding(.bottom, 22)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .allowsHitTesting(false)
    }
}
