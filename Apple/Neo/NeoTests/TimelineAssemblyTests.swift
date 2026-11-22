import XCTest
@testable import Neo

final class TimelineAssemblyTests: XCTestCase {
    func testFiltersMonthsAndWeightChange() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.locale = Locale(identifier: "en_US")
        let owner = UUID()
        let petID = UUID()
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 22))!
        let pet = Pet(
            id: petID,
            ownerId: owner,
            name: "Mango",
            species: .dog,
            breed: "",
            birthday: calendar.date(from: DateComponents(year: 2021, month: 3, day: 14)),
            gender: .unknown,
            adoptionDate: calendar.date(from: DateComponents(year: 2027, month: 1, day: 2)),
            weightValue: 70,
            weightUnit: .pounds,
            microchipId: nil,
            photoPath: nil,
            bio: "",
            favoriteToy: nil,
            isFavorite: false,
            createdAt: now,
            updatedAt: now
        )
        let nap = PetMoment(
            id: UUID(),
            ownerId: owner,
            petId: petID,
            title: "Afternoon Nap",
            caption: "Asleep in the sun.",
            category: .daily,
            momentDate: calendar.date(from: DateComponents(year: 2026, month: 11, day: 2))!,
            isFavorite: false,
            media: [],
            createdAt: now,
            updatedAt: now
        )
        let birthdayMoment = PetMoment(
            id: UUID(),
            ownerId: owner,
            petId: petID,
            title: "Fifth birthday",
            caption: "",
            category: .milestone,
            momentDate: calendar.date(from: DateComponents(year: 2026, month: 3, day: 14))!,
            isFavorite: false,
            media: [],
            createdAt: now,
            updatedAt: now
        )
        let earlier = WeightEntry(
            id: UUID(),
            ownerId: owner,
            petId: petID,
            measuredOn: calendar.date(from: DateComponents(year: 2026, month: 9, day: 1))!,
            weightValue: 28.1,
            weightUnit: .kilograms,
            source: WeightEntry.sourceOwnerReported,
            createdAt: now,
            updatedAt: now
        )
        let later = WeightEntry(
            id: UUID(),
            ownerId: owner,
            petId: petID,
            measuredOn: calendar.date(from: DateComponents(year: 2026, month: 11, day: 8))!,
            weightValue: 62.0,
            weightUnit: .pounds,
            source: WeightEntry.sourceOwnerReported,
            createdAt: now,
            updatedAt: now
        )
        let check = PawCheck(
            id: UUID(),
            ownerId: owner,
            petId: petID,
            observationDate: calendar.date(from: DateComponents(year: 2026, month: 11, day: 20))!,
            appetite: .less,
            energy: .normal,
            mood: .quiet,
            observations: [.scratching],
            note: "Still asking for dinner.",
            source: PawCheck.sourceOwnerReported,
            createdAt: now,
            updatedAt: now
        )

        let events = TimelineAssembly.events(
            pet: pet,
            moments: [birthdayMoment, nap],
            checks: [check],
            weights: [later, earlier],
            now: now,
            calendar: calendar
        )

        XCTAssertFalse(events.contains { $0.title == "Adoption" })
        XCTAssertEqual(events.first?.title, "Paw Check")
        XCTAssertEqual(events.first?.detail, "Wellness check-in completed.")
        XCTAssertFalse(events.first?.metadata?.localizedCaseInsensitiveContains("healthy") ?? false)
        let weight = try! XCTUnwrap(events.first { $0.source == .weight(later.id) })
        XCTAssertEqual(weight.detail?.contains("62"), true)
        XCTAssertEqual(weight.detail?.contains("lbs"), true)
        XCTAssertNotNil(weight.metadata)
        XCTAssertTrue(weight.metadata?.contains("lbs") == true)
        let firstWeight = try! XCTUnwrap(events.first { $0.source == .weight(earlier.id) })
        XCTAssertNil(firstWeight.metadata)
        XCTAssertTrue(events.contains { $0.title == "Birthday" && $0.category == .milestones })

        let months = TimelineAssembly.months(from: events, matching: .all, calendar: calendar)
        XCTAssertEqual(months.map(\.id), ["2026-11", "2026-09", "2026-03", "2021-03"])
        XCTAssertEqual(months[0].events.map(\.title), ["Paw Check", "Weight Update", "Afternoon Nap"])
        XCTAssertEqual(TimelineAssembly.months(from: events, matching: .moments, calendar: calendar).flatMap(\.events).map(\.title), ["Afternoon Nap"])
        XCTAssertEqual(
            TimelineAssembly.months(from: events, matching: .milestones, calendar: calendar).flatMap(\.events).map(\.title),
            ["Fifth birthday", "Birthday"]
        )
        XCTAssertEqual(TimelineAssembly.months(from: events, matching: .wellness, calendar: calendar).flatMap(\.events).map(\.title), ["Paw Check"])
        XCTAssertEqual(TimelineAssembly.months(from: events, matching: .health, calendar: calendar).flatMap(\.events).count, 2)
        XCTAssertEqual(TimelineAssembly.monthID(for: later.measuredOn, calendar: calendar), "2026-11")
    }
}
