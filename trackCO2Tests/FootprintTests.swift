//
//  FootprintTests.swift
//  trackCO2Tests
//

import Foundation
import SwiftData
import Testing
@testable import trackCO2

@Suite(.serialized)
@MainActor
struct FootprintTests {
    private func context() throws -> ModelContext {
        let schema = Schema([Activity.self, FavoritePlace.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        return ModelContext(try ModelContainer(for: schema, configurations: config))
    }

    private func profile(_ change: (inout FootprintProfile) -> Void = { _ in }) -> FootprintProfile {
        var p = FootprintProfile()
        p.countryCode = "IT"; p.car = .petrol
        change(&p)
        return p
    }

    // MARK: Values

    @Test func electricityFollowsTheCountry() {
        #expect(EmissionCatalog.factor(for: .electricity, profile: profile { $0.countryCode = "SE" }) < 0.04)
        #expect(EmissionCatalog.factor(for: .electricity, profile: profile { $0.countryCode = "PL" }) > 0.58)
        #expect(CountryData.find("ZZ") == .europeanUnion)
    }

    @Test func carDependsOnFuelConsumptionAndPassengers() {
        #expect(EmissionCatalog.carKgPerKm(profile: profile()) == 0.17048)
        #expect(EmissionCatalog.carKgPerKm(profile: profile { $0.passengers = 2 }) == 0.08524)
        let own = EmissionCatalog.carKgPerKm(profile: profile { $0.litersPer100Km = 5 })
        #expect(abs(own - 0.1155) < 0.0001)
        let electric = EmissionCatalog.carKgPerKm(profile: profile { $0.car = .electric; $0.countryCode = "FR" })
        #expect(electric < 0.01)
    }

    @Test func everyTypeHasASignThatMatchesItsMeaning() {
        for type in ActivityEmissionType.allCases {
            let value = EmissionCatalog.factor(for: type, profile: profile())
            #expect(type.isCO2Reducing ? value < 0 : value > 0, "\(type)")
        }
    }

    @Test func countriesAreUnique() {
        #expect(Set(CountryData.all.map(\.code)).count == CountryData.all.count)
    }

    // MARK: Totals

    @Test func walkingNeverCancelsDriving() throws {
        let context = try context()
        let car = Activity(type: .car, name: "Car Travel", co2Emission: 0.17)
        let walk = Activity(type: .walking, name: "Walking", co2Emission: -0.17)
        context.insert(car); context.insert(walk)
        context.insert(ActivityEvent(quantity: 10, activity: car))
        context.insert(ActivityEvent(quantity: 10, activity: walk))
        try context.save()
        let all = try context.fetch(FetchDescriptor<Activity>())
        #expect(abs(calculateWeeklyEmitted(activities: all) - 1.7) < 0.001)
        #expect(abs(calculateCO2Totals(activities: all).compensation - 1.7) < 0.001)
        #expect(abs((dailyEmissions(activities: all)[Calendar.current.startOfDay(for: .now)] ?? 0) - 1.7) < 0.001)
    }

    @Test func editingAnActivityKeepsPastEntries() throws {
        let context = try context()
        let car = Activity(type: .car, name: "Car Travel", co2Emission: 0.15)
        context.insert(car)
        let event = ActivityEvent(quantity: 100, activity: car)
        context.insert(event)
        car.co2Emission = 0.5
        #expect(abs(event.emittedKg - 15) < 0.001)
    }

    @Test func moodScale() {
        #expect(healthScore(emitted: 0, budget: 100) == 1)
        #expect(healthScore(emitted: 100, budget: 100) == 0.5)
        #expect(healthScore(emitted: 300, budget: 100) == 0)
        #expect(healthScore(emitted: 1, budget: 0) == 0)
    }

    // MARK: Update from 1.0.10

    @Test func updateFreezesHistoryAndKeepsEditedValues() throws {
        let context = try context()
        let defaults = UserDefaults(suiteName: "test.\(UUID())")!
        let bus = Activity(type: .bus, name: "Bus Travel", co2Emission: 0.08)
        let edited = Activity(type: .train, name: "Train Travel", co2Emission: 0.01)
        let custom = Activity(type: .bus, name: "Night bus", co2Emission: 0.08)
        [bus, edited, custom].forEach(context.insert)
        let old = ActivityEvent(quantity: 10, activity: bus)
        old.factor = nil
        context.insert(old)
        try context.save()

        EmissionUpdater.run(in: context, defaults: defaults)
        #expect(bus.co2Emission == 0.0965)
        #expect(edited.co2Emission == 0.01)
        #expect(custom.co2Emission == 0.08)
        #expect(abs(old.emittedKg - 0.8) < 0.0001)

        bus.co2Emission = 0.08
        EmissionUpdater.run(in: context, defaults: defaults)
        #expect(bus.co2Emission == 0.08, "The update must run once")
    }

    // MARK: Estimate

    @Test func estimateReactsToLifestyle() {
        let base = FootprintEstimate(profile: profile())
        #expect((3...12).contains(base.totalTonnes))
        #expect(FootprintEstimate(profile: profile { $0.diet = .vegan }).totalKg < base.totalKg)
        #expect(FootprintEstimate(profile: profile { $0.longFlightsPerYear = 1 }).totalKg > base.totalKg + 2000)
        #expect(!FootprintEstimate(profile: profile { $0.car = .none }).parts.contains { $0.part == .car })
        #expect(base.weeklyBudget(cut: 0.2) < base.trackableWeeklyKg)
    }

    // MARK: Trips

    private func fix(_ meters: Double, _ seconds: Double, accuracy: Double = 5, speed: Double = -1) -> TripMeter.Fix {
        .init(latitude: 45 + meters / 111_195, longitude: 9, accuracy: accuracy, speed: speed, time: Date(timeIntervalSince1970: seconds))
    }

    @Test func meterMeasuresDistancePerMode() {
        var meter = TripMeter()
        meter.add(fix(0, 0), detected: .walk)
        for i in 1...10 { meter.add(fix(Double(i) * 50, Double(i) * 36), detected: .walk) }
        for i in 1...10 { meter.add(fix(500 + Double(i) * 500, 360 + Double(i) * 30), detected: .vehicle) }
        #expect(abs(meter.km(.walk) - 0.5) < 0.01)
        #expect(abs(meter.km(.vehicle) - 5) < 0.05)
    }

    @Test func meterIgnoresNoise() {
        var meter = TripMeter()
        meter.add(fix(0, 0), detected: nil)
        for i in 1...50 { meter.add(fix(Double(i % 2) * 5, Double(i)), detected: nil) }
        #expect(meter.totalMeters == 0, "Standing still")
        meter.add(fix(400, 60, accuracy: 500), detected: nil)
        #expect(meter.totalMeters == 0, "Poor accuracy")
        meter.add(fix(50_000, 70), detected: nil)
        #expect(meter.totalMeters == 0, "GPS jump")
        meter.add(fix(100, 30), detected: nil)
        #expect(meter.totalMeters > 90, "Recovers after a jump")
    }

    @Test func speedFallback() {
        #expect(TripMeter.mode(forSpeed: 1.4) == .walk)
        #expect(TripMeter.mode(forSpeed: 5) == .bike)
        #expect(TripMeter.mode(forSpeed: 20) == .vehicle)
    }

    @Test func routesAreRememberedBothWays() {
        let memory = RouteMemory(defaults: UserDefaults(suiteName: "test.\(UUID())")!)
        let home = fix(0, 0), work = fix(8000, 900)
        memory.remember(.train, from: home, to: work)
        #expect(memory.vehicle(from: work, to: home) == .train)
        #expect(memory.vehicle(from: home, to: fix(20_000, 1)) == nil)
    }

    // MARK: Lessons and weekly step

    private func log(_ type: ActivityEmissionType, _ quantity: Double, daysAgo: Double, in context: ModelContext) -> ActivityEvent {
        let all = (try? context.fetch(FetchDescriptor<Activity>())) ?? []
        let activity = all.first { $0.type == type } ?? Activity(
            type: type, name: type.defaultNameKey, co2Emission: EmissionCatalog.factor(for: type, profile: profile()))
        context.insert(activity)
        let event = ActivityEvent(quantity: quantity, activity: activity)
        event.createdAt = .now.addingTimeInterval(-daysAgo * 86_400)
        context.insert(event)
        return event
    }

    @Test func biggestSavingComesFirst() throws {
        let context = try context()
        let events = [log(.car, 20, daysAgo: 1, in: context), log(.beef, 0.3, daysAgo: 2, in: context)]
        let options = BestStep.options(events: events, profile: profile())
        #expect(options.first?.kind == .beef)
        #expect(options.contains { $0.kind == .train })
        #expect(options.allSatisfy { $0.savesKg > 0 })
        #expect(!BestStep.options(events: [], profile: profile { $0.diet = .vegan; $0.car = .none }).isEmpty)
    }

    @Test func stepIsCheckedAfterAWeek() throws {
        let context = try context()
        let start = Date.now.addingTimeInterval(-8 * 86_400)
        let before = log(.car, 100, daysAgo: 10, in: context)
        let step = StepCommitment(kind: .train, events: [before], now: start)
        #expect(step.result(events: [before], now: start) == .running(until: start.addingTimeInterval(7 * 86_400)))
        #expect(step.result(events: [before]) == .noData, "Silence isn't success")
        let after = log(.car, 40, daysAgo: 5, in: context)
        guard case .worked(let less) = step.result(events: [before, after]) else { Issue.record("expected worked"); return }
        #expect(abs(less - 60 * 0.17048) < 0.01)
        let more = log(.car, 90, daysAgo: 4, in: context)
        #expect(step.result(events: [before, after, more]) == .noDrop)
    }

    @Test func lessonsFollowWhatWasLogged() {
        #expect(Lesson.next(recentTypes: [.beef, .car], read: []).id == "beef")
        #expect(Lesson.next(recentTypes: [.beef, .car], read: ["beef"]).id == "share")
        let everything = Lesson.all.map(\.id)
        #expect(Lesson.next(recentTypes: [], read: everything).id == everything.first)
        #expect(Lesson.all.allSatisfy { !$0.title.hasPrefix("lesson.") && !$0.body.hasPrefix("lesson.") })
        #expect(BestStep.Kind.allCases.allSatisfy { !$0.title.hasPrefix("step.") })
    }

    /// The figures quoted in the lessons must match the catalog.
    @Test func lessonNumbersMatchTheCatalog() {
        #expect((3000 * EmissionCatalog.shortFlightKgPerKm / 450).rounded() == 1)
        #expect(3000 * EmissionCatalog.shortFlightKgPerKm / EmissionCatalog.petrolKgPerKm > 2600)
        #expect((0.036 / EmissionCatalog.petrolKgPerKm * 10).rounded() == 2)
        let ratio = EmissionCatalog.petrolKgPerKm / EmissionCatalog.factor(for: .train)
        #expect((4.5..<5).contains(ratio))
    }

    @Test func distancesUseMilesWhereExpected() {
        let us = Locale(identifier: "en_US"), it = Locale(identifier: "it_IT")
        #expect(DistanceFormat.string(km: 16.09344, usesMiles: true, locale: us) == "10.0 mi")
        #expect(DistanceFormat.string(km: 2.44, usesMiles: false, locale: it) == "2,4 km")
    }

    /// Home recalculates these on every change, so a year of heavy use has to stay fast.
    @Test func aYearOfEntriesStaysFast() throws {
        let context = try context()
        let activity = Activity(type: .car, name: "Car", co2Emission: 0.17)
        context.insert(activity)
        let noon = Calendar.current.startOfDay(for: .now)
        for day in 0..<365 {
            for _ in 0..<8 {
                let event = ActivityEvent(quantity: 1, activity: activity)
                event.createdAt = Calendar.current.date(byAdding: .day, value: -day, to: noon)!
                context.insert(event)
            }
        }
        try context.save()
        var streak = 0
        let time = ContinuousClock().measure { streak = calculateCurrentStreak(activities: [activity]) }
        #expect(streak == 365)
        #expect(time < .milliseconds(500), "took \(time)")
        print("STREAK_TIME \(time)")
    }

    /// The App Group must not move the database: existing users would see an empty app.
    @Test func databaseStaysInTheAppContainer() throws {
        let url = try #require(AppDatabase.container.configurations.first?.url)
        #expect(url == URL.applicationSupportDirectory.appending(path: "default.store"))
    }

    @Test func plannerSkipsUnrealisticTravel() {
        #expect(!RouteOption.isRealistic(.walking, km: 277, hasRoad: true))
        #expect(RouteOption.isRealistic(.walking, km: 3, hasRoad: true))
        #expect(!RouteOption.isRealistic(.boat, km: 200, hasRoad: true))
        #expect(!RouteOption.isRealistic(.airplane, km: 50, hasRoad: true))
        #expect(RouteOption.isRealistic(.train, km: 277, hasRoad: true))
    }

    // MARK: Review, drives, tips

    @Test func reviewWaitsUntilPeopleKnowTheApp() {
        func entry(daysAgo: Double = 0, trip: Bool = false) -> ActivityEvent {
            let event = ActivityEvent(quantity: 1, activity: nil)
            event.createdAt = .now.addingTimeInterval(-daysAgo * 86_400)
            if trip { event.tripID = UUID() }
            return event
        }
        #expect(!AppReviewManager.knowsTheApp(events: []))
        #expect(!AppReviewManager.knowsTheApp(events: [entry()]))
        #expect(AppReviewManager.knowsTheApp(events: [entry(), entry(daysAgo: 1)]))
        #expect(AppReviewManager.knowsTheApp(events: [entry(), entry(), entry()]))
        #expect(AppReviewManager.knowsTheApp(events: [entry(trip: true)]))
    }

    @Test func drivesAreToldApartFromWalks() {
        let drive = DriveDetector.Sample(isDriving: true, isMovingOtherwise: false, isConfident: true)
        let walk = DriveDetector.Sample(isDriving: false, isMovingOtherwise: true, isConfident: true)
        let still = DriveDetector.Sample(isDriving: false, isMovingOtherwise: false, isConfident: true)
        let unsure = DriveDetector.Sample(isDriving: true, isMovingOtherwise: false, isConfident: false)
        #expect(DriveDetector.isDriving([walk, drive]))
        #expect(DriveDetector.isDriving([drive, still]))
        #expect(!DriveDetector.isDriving([drive, walk]))
        #expect(!DriveDetector.isDriving([walk, unsure]))
        #expect(!DriveDetector.isDriving([]))
    }

    @Test func writtenTipsNeverCarryNumbers() {
        #expect(PersonalTipFilter.isSafe("Less CO2 on your way to work"))
        #expect(!PersonalTipFilter.isSafe("Save 5 kg a week"))
        #expect(!PersonalTipFilter.isSafe("Cut it by ½"))
        #expect(!PersonalTipFilter.isSafe("  "))
    }

    @Test func tipContextDescribesHabitsWithoutFigures() throws {
        let context = try context()
        let car = Activity(type: .car, name: "Car Travel", co2Emission: 0.17)
        context.insert(car)
        for day in 1...7 {
            let event = ActivityEvent(quantity: 12, activity: car)
            event.createdAt = .now.addingTimeInterval(-Double(day) * 86_400)
            context.insert(event)
        }
        let events = try context.fetch(FetchDescriptor<ActivityEvent>())
        let tips = TipContext(events: events, profile: profile())
        #expect(!tips.options.isEmpty)
        #expect(tips.habits.contains { $0.hasPrefix("Drives a car: several times a week") })
        #expect(tips.habits.allSatisfy(PersonalTipFilter.isSafe))
        #expect(tips.fact(for: .train)?.contains("7×") == true)
        #expect(tips.fact(for: .beef) == nil)
    }

    @Test func paywallOrderAndPastFamilyBuyers() {
        #expect(Store.paywallProductIds == [Store.lifetimeID, Store.yearlyID, Store.monthlyID])
        #expect(Store().productLifetimeIds.contains("com.giusscos.footprintFamilyLifetime"))
    }

    // MARK: Detail charts and trends

    private func log(_ type: ActivityEmissionType, _ quantity: Double, at date: Date, factor: Double, in context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<Activity>())) ?? []
        let activity = all.first { $0.type == type } ?? Activity(type: type, name: type.rawValue, co2Emission: factor)
        context.insert(activity)
        let event = ActivityEvent(quantity: quantity, activity: activity)
        event.createdAt = date
        context.insert(event)
    }

    @Test func detailTotalsMatchTheirBarsAndComparison() throws {
        let context = try context()
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = .current; calendar.firstWeekday = 2
        // A Thursday at noon.
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 12))!
        log(.car, 10, at: now.addingTimeInterval(-3_600), factor: 0.2, in: context)
        log(.beef, 1, at: now.addingTimeInterval(-86_400), factor: 30, in: context)
        log(.walking, 5, at: now.addingTimeInterval(-7_200), factor: -0.2, in: context)
        log(.car, 20, at: now.addingTimeInterval(-8 * 86_400), factor: 0.2, in: context)
        // Friday last week: later than "this point", so it must not count yet.
        log(.car, 100, at: now.addingTimeInterval(-6 * 86_400), factor: 0.2, in: context)
        let events = try context.fetch(FetchDescriptor<ActivityEvent>())

        let week = EntrySummary(kind: .emitted, range: .week, offset: 0, all: events, now: now, calendar: calendar)
        #expect(abs(week.total - 32) < 0.001)
        #expect(abs(week.bars.reduce(0) { $0 + $1.kg } - week.total) < 0.001)
        #expect(abs(week.rows.reduce(0) { $0 + $1.kg } - week.total) < 0.001)
        #expect(week.isRunning)
        #expect(abs((week.previous ?? 0) - 4) < 0.001)
        #expect(week.previousTotals.keys.allSatisfy { week.interval.contains($0) })
        #expect(abs(week.previousTotals.values.reduce(0, +) - 24) < 0.001)

        let avoided = EntrySummary(kind: .avoided, range: .day, offset: 0, all: events, now: now, calendar: calendar)
        #expect(abs(avoided.total - 1) < 0.001)
        #expect(EntrySummary(kind: .all, range: .all, offset: 0, all: events, now: now, calendar: calendar).events.count == 5)
    }

    @Test func trendsCompareWithTheUsualWeek() throws {
        let context = try context()
        let now = Date.now
        let day: TimeInterval = 86_400
        for week in 0..<4 { log(.car, week == 0 ? 100 : 50, at: now.addingTimeInterval(-Double(week) * 7 * day - day), factor: 0.2, in: context) }
        for week in 0..<4 { log(.beef, 1, at: now.addingTimeInterval(-Double(week) * 7 * day - day), factor: 30, in: context) }
        let trends = ActivityTrend.all(activities: try context.fetch(FetchDescriptor<Activity>()), now: now)
        let car = try #require(trends.first { $0.activity.type == .car })
        #expect(car.usual == 10)
        #expect(car.change == .more(10))
        #expect(trends.first { $0.activity.type == .beef }?.change == .same)
        #expect(ActivityTrend.worthATip(trends).map(\.activity.type) == [.car])
    }

    // MARK: Widgets

    @Test func widgetMatchesTheAppAndRollsOverAtMidnight() throws {
        let context = try context()
        let now = Calendar.current.startOfDay(for: .now).addingTimeInterval(12 * 3_600)
        // An entry dated later today counts the same everywhere.
        log(.car, 50, at: now.addingTimeInterval(3_600), factor: 0.2, in: context)
        for day in 1...8 { log(.car, 10, at: now.addingTimeInterval(-Double(day) * 86_400), factor: 0.2, in: context) }
        let activities = try context.fetch(FetchDescriptor<Activity>())
        let snapshot = WidgetBridge.snapshot(activities: activities, now: now)
        #expect(abs(WidgetBridge.week(activities: activities, now: now).emittedKg - 22) < 0.001)

        let today = WidgetWeek(snapshot, on: now)
        #expect(abs(today.emittedKg - 22) < 0.001)
        #expect(abs(today.emittedKg - calculateWeeklyEmitted(activities: activities, now: now)) < 0.001)
        #expect(today.streak == .safe(9))
        #expect(abs(today.score - healthScore(emitted: 22, budget: snapshot.budgetKg)) < 0.001)

        let tomorrow = WidgetWeek(snapshot, on: now.addingTimeInterval(86_400))
        #expect(abs(tomorrow.emittedKg - 20) < 0.001)
        #expect(tomorrow.streak == .atRisk(9))
        #expect(WidgetWeek(snapshot, on: now.addingTimeInterval(3 * 86_400)).streak == .none)
        #expect(WidgetWeek(snapshot, on: now.addingTimeInterval(30 * 86_400)).isEmpty)
    }
}
