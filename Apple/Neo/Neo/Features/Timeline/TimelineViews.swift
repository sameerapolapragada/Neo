import SwiftUI

struct MemoryTimelineView: View {
    var library: PetLibrary
    @Bindable var viewModel: MemoryTimelineViewModel
    var editing: ProfileEditingDependencies
    var board: MomentBoard
    var tabSelection: Binding<NeoSection>? = nil
    @State private var path = NavigationPath()
    @State private var filter: TimelineFilter = .all
    @State private var showCalendar = false
    @State private var calendarDate = Date()
    @State private var calendarMiss: String?
    @State private var scrollTarget: String?

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        header
                        filterBar
                        if let calendarMiss {
                            Text(calendarMiss)
                                .font(NeoFont.callout)
                                .foregroundStyle(NeoColor.espresso)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.bottom, NeoSpacing.md)
                        }
                        timelineContent
                    }
                    .padding(.horizontal, NeoSpacing.screenMargin)
                    .padding(.vertical, NeoSpacing.lg)
                }
                .onChange(of: scrollTarget) { _, target in
                    guard let target else { return }
                    withAnimation(.easeOut(duration: 0.25)) {
                        proxy.scrollTo(target, anchor: .top)
                    }
                }
            }
            .background(NeoColor.homeBackground.ignoresSafeArea())
            .neoTabBar(tabSelection)
            .navigationDestination(for: TimelineLink.self) { link in
                destination(link)
            }
            .refreshable {
                await reload()
            }
            .onChange(of: board.changeToken) { _, _ in
                Task { await viewModel.applyBoard() }
            }
            .sheet(isPresented: $showCalendar) {
                TimelineCalendarSheet(date: $calendarDate) {
                    showCalendar = false
                    Task { await jump(to: calendarDate) }
                }
            }
        }
        .onChange(of: library.activePet?.id) { _, id in
            viewModel.prepareDisplay(for: id)
        }
        .task(id: library.activePet?.id) {
            path = NavigationPath()
            filter = .all
            calendarMiss = nil
            await reload()
        }
        .onChange(of: path.count) { _, count in
            guard count == 0 else { return }
            Task { await viewModel.loadCare(pet: library.activePet, wellness: editing.wellness) }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: NeoSpacing.md) {
            NeoPetSwitcher(
                library: library,
                media: editing.media,
                canSwitch: true,
                onSelect: { library.select($0) },
                addPet: { addPetForm }
            )
            PetCreationNotice(library: library)
            HStack(alignment: .top, spacing: NeoSpacing.md) {
            VStack(alignment: .leading, spacing: NeoSpacing.xs) {
                Text(title)
                    .font(NeoFont.displayName)
                    .foregroundStyle(NeoColor.espresso)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(NeoFont.callout)
                    .foregroundStyle(NeoColor.espresso)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                showCalendar = true
            } label: {
                Image(systemName: "calendar")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(NeoColor.espresso)
                    .frame(width: NeoSpacing.minTapTarget, height: NeoSpacing.minTapTarget)
                    .background(NeoColor.white)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(NeoColor.homeBorder, lineWidth: 1))
            }
            .accessibilityLabel("Choose a date")
            }
        }
        .padding(.bottom, NeoSpacing.md)
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: NeoSpacing.sm) {
                ForEach(TimelineFilter.allCases) { item in
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) {
                            filter = item
                            calendarMiss = nil
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: item.symbol)
                            Text(item.rawValue)
                        }
                        .font(NeoFont.caption.weight(.semibold))
                        .foregroundStyle(filter == item ? NeoColor.white : NeoColor.espresso)
                        .padding(.horizontal, NeoSpacing.md)
                        .frame(minHeight: 36)
                        .background(filter == item ? NeoColor.espresso : NeoColor.white)
                        .clipShape(Capsule())
                        .shadow(color: NeoColor.espresso.opacity(0.06), radius: 4, y: 2)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.rawValue)
                    .accessibilityAddTraits(filter == item ? .isSelected : [])
                }
            }
            .padding(.vertical, 4)
        }
        .padding(.bottom, NeoSpacing.lg)
    }

    @ViewBuilder
    private var timelineContent: some View {
        switch viewModel.presentation(for: library.activePet) {
        case .noPet:
            EmptyStateView(
                title: "No timeline yet",
                message: "Create a pet profile to start the memory timeline.",
                systemImage: "book.closed"
            )
        case .loading:
            VStack(spacing: NeoSpacing.md) {
                TimelineCardSkeleton()
                TimelineCardSkeleton()
            }
            .accessibilityLabel("Loading timeline")
        case .failed:
            VStack(spacing: NeoSpacing.md) {
                EmptyStateView(
                    title: "Timeline unavailable",
                    message: viewModel.loadError ?? "We couldn't open this scrapbook.",
                    systemImage: "wifi.exclamationmark"
                )
                Button("Retry") {
                    Task { await reload() }
                }
                .buttonStyle(NeoPrimaryButtonStyle())
                .accessibilityLabel("Retry loading timeline")
            }
        case .empty:
            emptyJourney
        case .loaded:
            loadedTimeline
        }
    }

    @ViewBuilder
    private var loadedTimeline: some View {
        if let loadError = viewModel.loadError {
            InlineErrorText(message: loadError)
                .padding(.bottom, NeoSpacing.sm)
        }
        let months = viewModel.months(matching: filter)
        if months.isEmpty {
            filteredEmpty
        } else {
            monthSections(months)
            if viewModel.isLoadingMore {
                ProgressView("Loading older entries")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, NeoSpacing.md)
            }
        }
    }

    @ViewBuilder
    private func monthSections(_ months: [TimelineMonth]) -> some View {
        let lastID = months.last?.events.last?.id
        ForEach(Array(months.enumerated()), id: \.element.id) { monthIndex, month in
            TimelineMonthHeader(title: month.title, connectsAbove: monthIndex > 0)
                .id(month.id)
            ForEach(month.events) { event in
                let continues = event.id != lastID
                timelineRow(event, continues: continues)
                    .onAppear {
                        guard event.id == lastID, shouldPage else { return }
                        Task { await viewModel.loadMore() }
                    }
            }
        }
    }

    private var emptyJourney: some View {
        VStack(spacing: NeoSpacing.md) {
            EmptyStateView(
                title: "Every journey starts somewhere.",
                message: "Your pet's memories, milestones, and wellness check-ins will appear here.",
                systemImage: "book.closed"
            )
            if let pet = library.activePet {
                NavigationLink(value: TimelineLink.moment(.create(petId: pet.id, ownerId: pet.ownerId))) {
                    Text("Add a Moment")
                }
                .buttonStyle(NeoPrimaryButtonStyle())
                .accessibilityIdentifier("addTimelineMoment")
                if editing.wellness != nil {
                    NavigationLink(value: TimelineLink.pawCheck(Date())) {
                        Text("Start Paw Check")
                    }
                    .buttonStyle(NeoSecondaryButtonStyle())
                    .accessibilityIdentifier("startTimelinePawCheck")
                }
            }
        }
    }

    private var filteredEmpty: some View {
        VStack(spacing: NeoSpacing.md) {
            EmptyStateView(
                title: "No entries in this category yet.",
                message: "Try another filter, or look further back.",
                systemImage: "line.3.horizontal.decrease.circle"
            )
            Button("Show all") { filter = .all }
                .buttonStyle(NeoSecondaryButtonStyle())
            if viewModel.canLoadMore, filter != .health, filter != .wellness {
                Button("Check older entries") {
                    Task { await viewModel.loadMore() }
                }
                .buttonStyle(NeoQuietButtonStyle())
            }
        }
    }

    private var shouldPage: Bool {
        switch filter {
        case .all, .moments, .milestones: viewModel.canLoadMore
        case .health, .wellness: false
        }
    }

    @ViewBuilder
    private func timelineRow(_ event: TimelineEvent, continues: Bool) -> some View {
        let row = HStack(alignment: .top, spacing: NeoSpacing.sm) {
            TimelineMarker(symbol: event.symbol, filled: event.category == .milestones, continues: continues)
            TimelineEventCard(
                event: event,
                dateText: TimelineDateFormatting.fullDate(event.eventDate),
                imageURL: momentCover(for: event)
            )
            .padding(.bottom, continues ? NeoSpacing.md : 0)
        }
        if event.isNavigable, let link = link(for: event) {
            NavigationLink(value: link) { row }
                .buttonStyle(.plain)
                .accessibilityIdentifier("timelineEntry")
        } else if case .birthday = event.source {
            Button { tabSelection?.wrappedValue = .profile } label: { row }
                .buttonStyle(.plain)
        } else if case .adoption = event.source {
            Button { tabSelection?.wrappedValue = .profile } label: { row }
                .buttonStyle(.plain)
        } else {
            row
        }
    }

    private func momentCover(for event: TimelineEvent) -> URL? {
        guard case .moment(let id) = event.source else { return nil }
        return viewModel.coverURL(for: id)
    }

    private func link(for event: TimelineEvent) -> TimelineLink? {
        switch event.source {
        case .moment(let id):
            guard let moment = viewModel.moments.first(where: { $0.id == id }) else { return nil }
            return .moment(TimelineNavigation.detailRoute(for: moment))
        case .pawCheck:
            return .pawCheck(event.eventDate)
        case .weight(let id):
            return .weight(id)
        case .birthday, .adoption:
            return nil
        }
    }

    private var title: String {
        if let name = library.activePet?.name, !name.isEmpty {
            return "\(name)'s Timeline"
        }
        return "Timeline"
    }

    private var subtitle: String {
        if let name = library.activePet?.name, !name.isEmpty {
            return "A complete view of \(name)'s journey."
        }
        return "A complete view of their journey."
    }

    private func reload() async {
        await viewModel.load(pet: library.activePet)
        await viewModel.loadCare(pet: library.activePet, wellness: editing.wellness)
    }

    private func jump(to date: Date) async {
        await viewModel.loadThrough(date)
        let identifier = viewModel.monthID(for: date)
        let months = viewModel.months(matching: filter)
        if months.contains(where: { $0.id == identifier }) {
            calendarMiss = nil
            scrollTarget = identifier
        } else {
            calendarMiss = "No records in \(viewModel.monthTitle(for: date))."
        }
    }

    @ViewBuilder
    private func destination(_ link: TimelineLink) -> some View {
        switch link {
        case .moment(let route):
            momentDestination(route)
        case .pawCheck(let date):
            if let pet = library.activePet, let wellness = editing.wellness {
                PawCheckView(pet: pet, library: library, editing: editing, wellness: wellness, focusDate: date)
            } else {
                EmptyStateView(
                    title: "Paw Check unavailable",
                    message: "Add a pet profile before saving a check-in.",
                    systemImage: "pawprint"
                )
            }
        case .weight(let id):
            if let pet = library.activePet, let wellness = editing.wellness {
                WeightTrackerView(
                    pet: pet,
                    library: library,
                    editing: editing,
                    wellness: wellness,
                    profileWeight: pet.weightLabel(),
                    focusEntryID: id
                )
            } else {
                EmptyStateView(
                    title: "Weight record unavailable",
                    message: "That weight record isn't on this account.",
                    systemImage: "scalemass"
                )
            }
        case .addPet:
            addPetForm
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

    @ViewBuilder
    private func momentDestination(_ route: MomentRoute) -> some View {
        switch route {
        case .create(let petId, let ownerId):
            CreatePetMomentView(ownerId: ownerId, petId: petId, editing: editing, board: board, library: library)
        case .prompted(let petId, let ownerId, let prefill):
            CreatePetMomentView(ownerId: ownerId, petId: petId, editing: editing, board: board, prefill: prefill, library: library)
        case .detail(let momentId, let petId, let ownerId):
            if let pet = library.activePet, pet.id == petId, pet.ownerId == ownerId {
                MemoryDetailView(momentId: momentId, pet: pet, editing: editing, board: board)
            } else {
                EmptyStateView(
                    title: "Memory unavailable",
                    message: "That memory isn't on this account.",
                    systemImage: "photo"
                )
            }
        case .collection(let browse):
            MomentsCollectionView(library: library, editing: editing, board: board, browse: browse)
        case .tags:
            MomentTagDirectoryView(petName: library.activePet?.name ?? "Your pet")
        case .addPet:
            EditPetProfileView(ownerId: library.ownerId, pet: nil, editing: editing, library: library)
        }
    }
}

private enum TimelineLink: Hashable {
    case moment(MomentRoute)
    case pawCheck(Date)
    case weight(UUID)
    case addPet
}

private struct TimelineCalendarSheet: View {
    @Binding var date: Date
    var show: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: NeoSpacing.lg) {
                DatePicker("Date", selection: $date, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .tint(NeoColor.espresso)
                Button("Show this month", action: show)
                    .buttonStyle(NeoPrimaryButtonStyle())
                Spacer()
            }
            .padding(NeoSpacing.screenMargin)
            .background(NeoColor.homeBackground.ignoresSafeArea())
            .navigationTitle("Jump to a date")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
    }
}

struct TimelineMonthHeader: View {
    var title: String
    var connectsAbove: Bool

    var body: some View {
        HStack(alignment: .center, spacing: NeoSpacing.sm) {
            VStack(spacing: 0) {
                Rectangle()
                    .fill(connectsAbove ? TimelineMarker.line : Color.clear)
                    .frame(width: TimelineMarker.lineWidth, height: 14)
                Circle()
                    .fill(NeoColor.caramel)
                    .frame(width: 8, height: 8)
                Rectangle()
                    .fill(TimelineMarker.line)
                    .frame(width: TimelineMarker.lineWidth, height: 14)
            }
            .frame(width: TimelineMarker.columnWidth)
            .accessibilityHidden(true)
            Text(title)
                .font(.system(.subheadline, design: .serif).weight(.semibold))
                .foregroundStyle(NeoColor.espresso)
                .padding(.horizontal, NeoSpacing.md)
                .padding(.vertical, NeoSpacing.sm)
                .background(NeoColor.peach)
                .clipShape(Capsule())
            Spacer(minLength: 0)
        }
        .accessibilityAddTraits(.isHeader)
        .accessibilityLabel(title)
    }
}

struct TimelineMarker: View {
    static let columnWidth: CGFloat = 28
    static let lineWidth: CGFloat = 1.5
    static let line = NeoColor.caramel.opacity(0.7)

    var symbol: String
    var filled: Bool
    var continues: Bool

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(filled ? NeoColor.espresso : NeoColor.white)
                Circle()
                    .stroke(NeoColor.caramel, lineWidth: 1.5)
                Image(systemName: symbol)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(filled ? NeoColor.white : NeoColor.espresso)
            }
            .frame(width: 28, height: 28)
            if continues {
                Rectangle()
                    .fill(Self.line)
                    .frame(width: Self.lineWidth)
                    .frame(maxHeight: .infinity)
            }
        }
        .frame(width: Self.columnWidth, alignment: .top)
        .frame(maxHeight: .infinity, alignment: .top)
        .accessibilityHidden(true)
    }
}

struct TimelineEventCard: View {
    var event: TimelineEvent
    var dateText: String
    var imageURL: URL?

    var body: some View {
        HStack(alignment: .top, spacing: NeoSpacing.sm) {
            VStack(alignment: .leading, spacing: NeoSpacing.xs) {
                HStack(alignment: .firstTextBaseline, spacing: NeoSpacing.sm) {
                    Image(systemName: event.symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(NeoColor.espresso)
                        .accessibilityHidden(true)
                    Text(event.title)
                        .font(NeoFont.cardTitle)
                        .foregroundStyle(NeoColor.espresso)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    if event.isNavigable || event.source == .birthday || event.source == .adoption {
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(NeoColor.caramel)
                            .accessibilityHidden(true)
                    }
                }
                if let detail = event.detail, !detail.isEmpty {
                    Text(detail)
                        .font(NeoFont.caption)
                        .foregroundStyle(NeoColor.warmBrown)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                }
                if let metadata = event.metadata, !metadata.isEmpty {
                    Text(metadata)
                        .font(NeoFont.caption.weight(.semibold))
                        .foregroundStyle(NeoColor.espresso)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                }
                Text(dateText)
                    .font(NeoFont.caption)
                    .foregroundStyle(NeoColor.warmBrown)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if event.imagePath != nil || event.category == .moments {
                TimelineThumbnail(url: imageURL, path: event.imagePath)
            }
        }
        .padding(NeoSpacing.md)
        .frame(maxWidth: .infinity, minHeight: NeoSpacing.minTapTarget, alignment: .leading)
        .background(event.category == .wellness ? NeoColor.sage : NeoColor.white)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(NeoColor.homeBorder, lineWidth: 1)
        )
        .shadow(color: NeoColor.espresso.opacity(0.04), radius: 6, y: 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint(event.isNavigable ? "Opens this record" : "Opens the pet profile")
    }

    private var accessibilityText: String {
        [event.title, event.detail, event.metadata, dateText]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }
}

private struct TimelineThumbnail: View {
    var url: URL?
    var path: String?
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "pawprint")
                    .font(.body)
                    .foregroundStyle(NeoColor.warmBrown)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(NeoColor.subtleBeige)
            }
        }
        .frame(width: 72, height: 72)
        .background(NeoColor.subtleBeige)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityHidden(true)
        .task(id: path) {
            await load()
        }
    }

    private func load() async {
        guard let path, let url else {
            image = nil
            return
        }
        let key = FeedImageSizing.cacheKey(path: path, maxPixel: TimelineImageSizing.thumbnailMaxPixel)
        if let cached = await TimelineThumbnailCache.shared.data(for: key), let decoded = UIImage(data: cached) {
            image = decoded
            return
        }
        guard let thumbnail = await TimelineThumbnailLoader.jpegThumbnail(from: url) else { return }
        await TimelineThumbnailCache.shared.store(thumbnail, for: key)
        image = UIImage(data: thumbnail)
    }
}

private struct TimelineCardSkeleton: View {
    var body: some View {
        HStack(spacing: NeoSpacing.sm) {
            Circle()
                .fill(NeoColor.subtleBeige)
                .frame(width: 28, height: 28)
            RoundedRectangle(cornerRadius: NeoSpacing.controlRadius, style: .continuous)
                .fill(NeoColor.white)
                .frame(height: 88)
        }
        .accessibilityHidden(true)
    }
}

