import Foundation

enum TimelineCategory: String, CaseIterable, Identifiable, Sendable {
    case health
    case wellness
    case moments
    case milestones

    var id: String { rawValue }
}

enum TimelineFilter: String, CaseIterable, Identifiable, Sendable {
    case all = "All"
    case health = "Health"
    case wellness = "Wellness"
    case moments = "Moments"
    case milestones = "Milestones"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .all: "square.grid.2x2"
        case .health: "heart"
        case .wellness: "pawprint"
        case .moments: "photo"
        case .milestones: "star"
        }
    }

    var category: TimelineCategory? {
        switch self {
        case .all: nil
        case .health: .health
        case .wellness: .wellness
        case .moments: .moments
        case .milestones: .milestones
        }
    }
}

enum TimelineSource: Equatable, Sendable {
    case moment(UUID)
    case pawCheck(UUID)
    case weight(UUID)
    case birthday
    case adoption
}

struct TimelineEvent: Identifiable, Equatable, Sendable {
    var id: String
    var petId: UUID
    var category: TimelineCategory
    var title: String
    var detail: String?
    var metadata: String?
    var eventDate: Date
    var source: TimelineSource
    var symbol: String
    var imagePath: String?

    var isNavigable: Bool {
        switch source {
        case .birthday, .adoption: false
        case .moment, .pawCheck, .weight: true
        }
    }
}

struct TimelineMonth: Identifiable, Equatable, Sendable {
    var year: Int
    var month: Int
    var title: String
    var events: [TimelineEvent]

    var id: String { String(format: "%04d-%02d", year, month) }
}

enum TimelineAssembly {
    static func events(
        pet: Pet?,
        moments: [PetMoment],
        checks: [PawCheck],
        weights: [WeightEntry],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [TimelineEvent] {
        guard let pet else { return [] }
        let ownedMoments = moments.filter { $0.petId == pet.id && $0.ownerId == pet.ownerId }
        let ownedChecks = checks.filter { $0.petId == pet.id && $0.ownerId == pet.ownerId }
        let ownedWeights = weights.filter { $0.petId == pet.id && $0.ownerId == pet.ownerId }
        var events = ownedMoments.map { momentEvent($0) }
        events.append(contentsOf: ownedChecks.map { pawEvent($0) })
        events.append(contentsOf: weightEvents(ownedWeights))
        if let birthday = occurred(pet.birthday, now: now, calendar: calendar) {
            events.append(
                TimelineEvent(
                    id: "birthday:\(pet.id.uuidString)",
                    petId: pet.id,
                    category: .milestones,
                    title: "Birthday",
                    detail: "\(pet.name)'s birthday.",
                    metadata: nil,
                    eventDate: birthday,
                    source: .birthday,
                    symbol: "gift",
                    imagePath: nil
                )
            )
        }
        if let adoption = occurred(pet.adoptionDate, now: now, calendar: calendar) {
            events.append(
                TimelineEvent(
                    id: "adoption:\(pet.id.uuidString)",
                    petId: pet.id,
                    category: .milestones,
                    title: "Adoption",
                    detail: "The day \(pet.name) came home.",
                    metadata: nil,
                    eventDate: adoption,
                    source: .adoption,
                    symbol: "house",
                    imagePath: nil
                )
            )
        }
        return events.sorted { comesBefore($0, $1) }
    }

    static func months(
        from events: [TimelineEvent],
        matching filter: TimelineFilter,
        calendar: Calendar = .current
    ) -> [TimelineMonth] {
        let visible = events.filter { event in
            guard let category = filter.category else { return true }
            return event.category == category
        }
        var groups: [TimelineMonth] = []
        var indexByMonth: [String: Int] = [:]
        for event in visible {
            let year = calendar.component(.year, from: event.eventDate)
            let month = calendar.component(.month, from: event.eventDate)
            let key = String(format: "%04d-%02d", year, month)
            if let index = indexByMonth[key] {
                groups[index].events.append(event)
            } else {
                indexByMonth[key] = groups.count
                groups.append(
                    TimelineMonth(
                        year: year,
                        month: month,
                        title: monthTitle(year: year, month: month, calendar: calendar),
                        events: [event]
                    )
                )
            }
        }
        return groups
    }

    static func monthID(for date: Date, calendar: Calendar = .current) -> String {
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)
        return String(format: "%04d-%02d", year, month)
    }

    static func monthTitle(for date: Date, calendar: Calendar = .current) -> String {
        monthTitle(
            year: calendar.component(.year, from: date),
            month: calendar.component(.month, from: date),
            calendar: calendar
        )
    }

    static func weightChange(current: WeightEntry, previous: WeightEntry?) -> String? {
        guard let previous else { return nil }
        let baseline = previous.converted(to: current.weightUnit)
        let delta = current.weightValue - baseline
        let unit = current.weightUnit.rawValue
        if abs(delta) < 0.05 {
            return "0 \(unit)"
        }
        let arrow = delta < 0 ? "↓" : "↑"
        let amount = abs(delta).formatted(.number.precision(.fractionLength(0...1)))
        return "\(arrow) \(amount) \(unit)"
    }

    static func pawMetadata(_ check: PawCheck) -> String? {
        var parts: [String] = []
        if let appetite = check.appetite {
            parts.append("Appetite: \(appetite.title)")
        }
        if let energy = check.energy {
            parts.append("Energy: \(energy.title)")
        }
        if let mood = check.mood {
            parts.append("Mood: \(mood.title)")
        }
        if !check.observations.isEmpty {
            parts.append(check.observations.map(\.title).joined(separator: ", "))
        }
        if let note = check.note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            parts.append(note)
        }
        if check.source == PawCheck.sourceOwnerReported {
            parts.append("Owner reported")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private static func momentEvent(_ moment: PetMoment) -> TimelineEvent {
        let milestone = moment.category == .milestone
        let caption = TimelineCaption.preview(moment.caption)
        return TimelineEvent(
            id: "moment:\(moment.id.uuidString)",
            petId: moment.petId,
            category: milestone ? .milestones : .moments,
            title: moment.title,
            detail: caption.isEmpty ? nil : caption,
            metadata: nil,
            eventDate: moment.momentDate,
            source: .moment(moment.id),
            symbol: milestone ? "star" : "photo",
            imagePath: moment.coverPath
        )
    }

    private static func pawEvent(_ check: PawCheck) -> TimelineEvent {
        TimelineEvent(
            id: "paw:\(check.id.uuidString)",
            petId: check.petId,
            category: .wellness,
            title: "Paw Check",
            detail: "Wellness check-in completed.",
            metadata: pawMetadata(check),
            eventDate: check.observationDate,
            source: .pawCheck(check.id),
            symbol: "pawprint",
            imagePath: nil
        )
    }

    private static func weightEvents(_ weights: [WeightEntry]) -> [TimelineEvent] {
        let chronological = weights.sorted { lhs, rhs in
            comesAfterWeight(rhs, lhs)
        }
        return chronological.enumerated().map { index, entry in
            let previous = index > 0 ? chronological[index - 1] : nil
            return TimelineEvent(
                id: "weight:\(entry.id.uuidString)",
                petId: entry.petId,
                category: .health,
                title: "Weight Update",
                detail: entry.label(),
                metadata: weightChange(current: entry, previous: previous),
                eventDate: entry.measuredOn,
                source: .weight(entry.id),
                symbol: "scalemass",
                imagePath: nil
            )
        }
    }

    private static func occurred(_ date: Date?, now: Date, calendar: Calendar) -> Date? {
        guard let date else { return nil }
        let day = calendar.startOfDay(for: date)
        guard day <= calendar.startOfDay(for: now) else { return nil }
        return day
    }

    private static func comesBefore(_ lhs: TimelineEvent, _ rhs: TimelineEvent) -> Bool {
        if lhs.eventDate != rhs.eventDate { return lhs.eventDate > rhs.eventDate }
        return lhs.id > rhs.id
    }

    private static func comesAfterWeight(_ lhs: WeightEntry, _ rhs: WeightEntry) -> Bool {
        if lhs.measuredOn != rhs.measuredOn { return lhs.measuredOn < rhs.measuredOn }
        if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    private static func monthTitle(year: Int, month: Int, calendar: Calendar) -> String {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = 1
        let date = calendar.date(from: components) ?? .now
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = calendar.locale ?? Locale.current
        formatter.timeZone = calendar.timeZone
        formatter.setLocalizedDateFormatFromTemplate("yMMMM")
        return formatter.string(from: date)
    }
}
