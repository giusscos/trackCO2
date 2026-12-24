//
//  AppReviewManager.swift
//  trackCO2
//

import Foundation

/// Decides when to show Apple's rating prompt: right after someone logs or saves a trip, once they know the app.
enum AppReviewManager {
    private static let lastRequestedAtKey = "reviewLastRequestedAt"
    private static let requestCountKey = "reviewRequestCount"
    private static let snoozedUntilKey = "reviewSnoozedUntil"

    static let promptDelay: TimeInterval = 1.5
    static let writeReviewURL = URL(string: "https://apps.apple.com/app/id6748361581?action=write-review")!
    private static let cooldownDays = 120
    private static let maxRequestAttempts = 3

    static func shouldRequestReview(activities: [Activity]) -> Bool {
        let defaults = UserDefaults.standard
        guard defaults.integer(forKey: requestCountKey) < maxRequestAttempts else { return false }
        let now = Date.now.timeIntervalSince1970
        guard now >= defaults.double(forKey: snoozedUntilKey) else { return false }
        let last = defaults.double(forKey: lastRequestedAtKey)
        guard last == 0 || now >= last + Double(cooldownDays) * 86_400 else { return false }
        return knowsTheApp(events: activities.flatMap { $0.events ?? [] })
    }

    /// Three entries, one tracked trip, or entries on two different days.
    static func knowsTheApp(events: [ActivityEvent]) -> Bool {
        events.count >= 3
            || events.contains { $0.tripID != nil }
            || Set(events.map { Calendar.current.startOfDay(for: $0.createdAt) }).count >= 2
    }

    static func markReviewRequested(on date: Date = .now) {
        let defaults = UserDefaults.standard
        defaults.set(date.timeIntervalSince1970, forKey: lastRequestedAtKey)
        defaults.set(defaults.integer(forKey: requestCountKey) + 1, forKey: requestCountKey)
    }

    /// After "Not now", leave people alone for a while.
    static func snooze(days: Double = 14) {
        UserDefaults.standard.set(Date.now.timeIntervalSince1970 + days * 86_400, forKey: snoozedUntilKey)
    }
}
