//
//  EmissionUpdater.swift
//  trackCO2
//

import Foundation
import SwiftData

enum EmissionUpdater {
    private static let versionKey = "emissionDataVersion"
    private static let currentVersion = 2

    /// Freezes the value of past entries, then moves untouched defaults to the sourced catalog. Safe to call on every launch.
    static func run(in context: ModelContext, defaults: UserDefaults = .standard) {
        let activities = (try? context.fetch(FetchDescriptor<Activity>())) ?? []
        freezePastEntries(activities)
        guard defaults.integer(forKey: versionKey) < currentVersion else { return }
        let profile = FootprintProfile.current
        for activity in activities where isDefault(activity, value: EmissionCatalog.legacyFactor(for: activity.type)) {
            activity.co2Emission = EmissionCatalog.factor(for: activity.type, profile: profile)
        }
        if (try? context.save()) != nil {
            defaults.set(currentVersion, forKey: versionKey)
        }
    }

    /// Saves the profile and updates defaults that depend on it. Edited values and past entries stay as they are.
    static func apply(_ profile: FootprintProfile, in context: ModelContext) {
        let old = FootprintProfile.current
        profile.save()
        let activities = (try? context.fetch(FetchDescriptor<Activity>())) ?? []
        freezePastEntries(activities)
        for activity in activities where isDefault(activity, value: EmissionCatalog.factor(for: activity.type, profile: old)) {
            activity.co2Emission = EmissionCatalog.factor(for: activity.type, profile: profile)
        }
        try? context.save()
    }

    private static func freezePastEntries(_ activities: [Activity]) {
        for activity in activities {
            for event in activity.events ?? [] where event.factor == nil {
                event.factor = activity.co2Emission
            }
        }
    }

    private static func isDefault(_ activity: Activity, value: Double) -> Bool {
        ActivityEmissionType.isKnownDefaultName(activity.name, for: activity.type) && abs(activity.co2Emission - value) < 0.0001
    }
}
