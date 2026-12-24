//
//  DevelopmentDataManager.swift
//  trackCO2
//

import Foundation
import SwiftData
import UserNotifications
import WidgetKit

#if DEBUG

private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

enum DevelopmentDataManager {
    static func eraseAllData(in context: ModelContext) throws {
        try context.delete(model: Activity.self)
        try context.delete(model: FavoritePlace.self)
        try context.save()
    }

    /// Back to a fresh install: entries, trips, places, settings and onboarding.
    @MainActor static func fullReset(in context: ModelContext) throws {
        try eraseAllData(in: context)
        TripTracker.shared.discard()
        TripTracker.shared.setDetectsDrives(false)
        // One by one, so views that watch a setting notice it.
        let defaults = UserDefaults.standard
        let saved = Bundle.main.bundleIdentifier.flatMap { defaults.persistentDomain(forName: $0) } ?? [:]
        for key in saved.keys { defaults.removeObject(forKey: key) }
        defaults.set(false, forKey: "hasCompletedOnboarding")
        UserDefaults(suiteName: WidgetSnapshot.appGroup)?.removePersistentDomain(forName: WidgetSnapshot.appGroup)
        WidgetCenter.shared.reloadAllTimelines()
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    static func generateMockData(in context: ModelContext) throws {
        let activities = try ensureDefaultActivities(in: context)
        try insertMockEvents(for: activities, in: context)
        try insertTrips(for: activities, in: context)
        try insertMockFavoritePlaces(in: context)
        try context.save()
    }

    /// Tidy, realistic dataset for App Store screenshots (launch with `-screenshotData`).
    static func generateScreenshotData(in context: ModelContext) throws {
        try eraseAllData(in: context)
        let activities = try ensureDefaultActivities(in: context)
        try insertEvents(plans: [
            (.car, 2, 12...24),
            (.train, 3, 15...35),
            (.bus, 4, 4...9),
            (.walking, 1, 1...3),
            (.biking, 2, 3...8),
            (.vegetables, 1, 0.3...0.6),
            (.chicken, 3, 0.15...0.25),
            (.beef, 6, 0.15...0.25),
            (.electricity, 1, 3...6),
        ], days: 175, skipping: [12, 13], for: activities, in: context)
        try insertTrips(for: activities, in: context)
        try insertMockFavoritePlaces(in: context)
        try context.save()
    }

    private static func ensureDefaultActivities(in context: ModelContext) throws -> [ActivityEmissionType: Activity] {
        let existing = try context.fetch(FetchDescriptor<Activity>())
        var byType = Dictionary(existing.map { ($0.type, $0) }, uniquingKeysWith: { first, _ in first })

        for template in defaultActivities where byType[template.type] == nil {
            let activity = Activity(
                type: template.type,
                name: template.type.defaultNameKey,
                activityDescription: template.activityDescription,
                quantityUnit: template.quantityUnit,
                emissionUnit: template.emissionUnit,
                co2Emission: template.co2Emission
            )
            context.insert(activity)
            byType[template.type] = activity
        }

        return byType
    }

    private static func insertMockEvents(for activities: [ActivityEmissionType: Activity], in context: ModelContext) throws {
        let eventPlans: [(ActivityEmissionType, Int, ClosedRange<Double>)] = [
            (.car, 1, 8...35),
            (.walking, 1, 1...6),
            (.biking, 2, 2...12),
            (.train, 3, 10...45),
            (.bus, 3, 3...15),
            (.beef, 5, 0.2...0.6),
            (.vegetables, 2, 0.3...1.2),
            (.electricity, 7, 5...18),
            (.recycling, 4, 1...5),
        ]
        try insertEvents(plans: eventPlans, days: 56, for: activities, in: context)
    }

    private static func insertEvents(
        plans eventPlans: [(ActivityEmissionType, Int, ClosedRange<Double>)],
        days: Int,
        skipping: Set<Int> = [],
        for activities: [ActivityEmissionType: Activity],
        in context: ModelContext
    ) throws {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // The same numbers every time, so screenshots match across languages.
        var random = SeededGenerator(state: 7)

        for dayOffset in 0..<days where !skipping.contains(dayOffset) {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: today) else { continue }

            for (type, interval, quantityRange) in eventPlans {
                guard dayOffset % interval == 0 else { continue }
                guard let activity = activities[type] else { continue }

                let event = ActivityEvent(
                    quantity: Double.random(in: quantityRange, using: &random),
                    activity: activity
                )
                event.createdAt = calendar.date(
                    bySettingHour: Int.random(in: 8...20, using: &random),
                    minute: Int.random(in: 0...59, using: &random),
                    second: 0,
                    of: date
                ) ?? date
                context.insert(event)
            }
        }
    }

    private static func insertTrips(for activities: [ActivityEmissionType: Activity], in context: ModelContext) throws {
        let trips: [(Double, [(ActivityEmissionType, Double, Double)])] = [
            (0.2, [(.walking, 0.9, 11), (.train, 18.4, 24)]),
            (1.3, [(.biking, 6.2, 22)]),
            (2.1, [(.car, 14.7, 21)]),
            (3.4, [(.walking, 0.6, 7), (.bus, 7.8, 19)]),
        ]
        for (daysAgo, legs) in trips {
            let id = UUID()
            for (type, km, minutes) in legs {
                let event = ActivityEvent(quantity: km, activity: activities[type])
                event.createdAt = .now.addingTimeInterval(-daysAgo * 86_400)
                event.tripID = id
                event.duration = minutes * 60
                context.insert(event)
            }
        }
    }

    private static func insertMockFavoritePlaces(in context: ModelContext) throws {
        let existing = try context.fetch(FetchDescriptor<FavoritePlace>())
        guard existing.isEmpty else { return }

        let places: [(String, String, Double, Double)] = [
            ("Home", "123 Green Street", 37.7749, -122.4194),
            ("Office", "Market Street", 37.7896, -122.4010),
            ("Grocery Store", "Mission District", 37.7599, -122.4148),
            ("Gym", "Fitness Center", 37.7849, -122.4094),
        ]

        for (name, subtitle, latitude, longitude) in places {
            context.insert(FavoritePlace(
                name: name,
                subtitle: subtitle,
                latitude: latitude,
                longitude: longitude
            ))
        }
    }
}

#endif
