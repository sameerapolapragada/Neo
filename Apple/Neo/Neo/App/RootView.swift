import SwiftUI

struct RootView: View {
    var app: AppModel
    @State private var signIn = SignInViewModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch app.gate {
            case .launching:
                ProgressView("Opening your scrapbook")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .needsConfiguration:
                NoticeView(
                    title: "Connect Supabase",
                    message: "Add your project URL and anon key in Apple/Neo/Config/Secrets.xcconfig, then rebuild. Use the anon or publishable key. Never put the service-role key in the app."
                )
            case .rejectedServiceRole:
                NoticeView(
                    title: "This key cannot be used",
                    message: "That value is a service-role key. It bypasses row security, so Neo will not start with it. Replace it with the anon or publishable key."
                )
            case .signedOut:
                SignInView(viewModel: signIn, app: app)
            case .chooseNewPassword:
                ResetPasswordView(app: app)
            case .ready:
                if let library = app.library, let dependencies = app.dependencies {
                    AuthenticatedExperience(app: app, library: library, dependencies: dependencies)
                } else {
                    ProgressView("Opening your scrapbook")
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(NeoColor.cream.ignoresSafeArea())
        .task {
            await app.bootstrap()
        }
        .onAppear {
            LittleMomentNotificationRouter.shared.onOpen = {
                app.openMomentsFromReminder()
            }
            LittleMomentNotificationRouter.shared.consumeIfNeeded()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await app.reconcileLittleMomentReminders() }
        }
        .onChange(of: app.gate) { _, gate in
            guard gate == .ready else { return }
            LittleMomentNotificationRouter.shared.consumeIfNeeded()
        }
    }
}

private struct NoticeView: View {
    var title: String
    var message: String

    var body: some View {
        ScreenScaffold {
            Text(title)
                .font(NeoFont.sectionTitle)
                .foregroundStyle(NeoColor.espresso)
            Text(message)
                .font(NeoFont.body)
                .foregroundStyle(NeoColor.black)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

enum NeoSection: Hashable {
    case home
    case moments
    case timeline
    case profile
}

struct MainTabView: View {
    var app: AppModel
    var library: PetLibrary
    var dependencies: AppDependencies
    @State private var profileModel: PetProfileViewModel
    @State private var momentsModel: PetMomentsViewModel
    @State private var timelineModel: MemoryTimelineViewModel
    @State private var board: MomentBoard
    @State private var section: NeoSection = .home

    init(app: AppModel, library: PetLibrary, dependencies: AppDependencies) {
        self.app = app
        self.library = library
        self.dependencies = dependencies
        let board = MomentBoard()
        _board = State(initialValue: board)
        _profileModel = State(
            initialValue: PetProfileViewModel(
                library: library,
                moments: dependencies.moments,
                media: dependencies.media,
                pets: dependencies.pets,
                board: board,
                petDeletion: dependencies.petDeletion
            )
        )
        _momentsModel = State(
            initialValue: PetMomentsViewModel(
                repository: dependencies.moments,
                media: dependencies.media,
                board: board
            )
        )
        _timelineModel = State(
            initialValue: MemoryTimelineViewModel(
                repository: dependencies.moments,
                media: dependencies.media,
                board: board
            )
        )
    }

    var body: some View {
        TabView(selection: $section) {
            HomeView(
                library: library,
                editing: dependencies.editing,
                section: $section
            )
            .toolbar(.hidden, for: .tabBar)
            .tag(NeoSection.home)

            PetMomentsView(
                library: library,
                viewModel: momentsModel,
                editing: dependencies.editing,
                board: board,
                littleMomentReveal: app.littleMomentReveal,
                tabSelection: $section
            )
            .toolbar(.hidden, for: .tabBar)
            .tag(NeoSection.moments)

            MemoryTimelineView(
                library: library,
                viewModel: timelineModel,
                editing: dependencies.editing,
                board: board,
                tabSelection: $section
            )
            .toolbar(.hidden, for: .tabBar)
            .tag(NeoSection.timeline)

            NavigationStack {
                PetProfileView(
                    library: library,
                    viewModel: profileModel,
                    editing: dependencies.editing,
                    app: app,
                    board: board,
                    tabSelection: $section
                )
            }
            .toolbar(.hidden, for: .tabBar)
            .tag(NeoSection.profile)
        }
        .onChange(of: app.littleMomentReveal) { _, token in
            if token > 0 { section = .moments }
        }
        .onChange(of: library.creationToast?.id) { _, id in
            if id != nil { section = .home }
        }
        .tint(NeoColor.espresso)
        .toolbar(.hidden, for: .tabBar)
        .toolbarBackground(.hidden, for: .tabBar)
    }
}
