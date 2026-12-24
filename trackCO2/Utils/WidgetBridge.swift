//
//  WidgetBridge.swift
//  trackCO2
//

import Foundation
import WidgetKit

enum WidgetBridge {
    /// Sends the last seven days to the widgets, only when something changed.
    static func refresh(activities: [Activity]) {
        let snapshot = snapshot(activities: activities)
        guard snapshot != WidgetSnapshot.load() else { return }
        snapshot.save()
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.kind)
    }

    /// The same seven days for the Home screen.
    static func week(activities: [Activity], now: Date = .now) -> WidgetWeek {
        let stored = UserDefaults.standard.double(forKey: "weeklyBudgetKg")
        let days = dailyEmissions(activities: activities)
            .filter { $0.key >= weekStart(now: now) && $0.key <= now }
            .map { WidgetSnapshot.Day(date: $0.key, kg: $0.value) }
        return WidgetWeek(
            WidgetSnapshot(budgetKg: stored > 0 ? stored : 115, days: days, streak: 0, lastLogged: nil, step: nil), on: now
        )
    }

    static func snapshot(activities: [Activity], now: Date = .now) -> WidgetSnapshot {
        let stored = UserDefaults.standard.double(forKey: "weeklyBudgetKg")
        let logged = dailyEmissions(activities: activities).filter { $0.key <= now }
        let last = logged.keys.max()
        let start = weekStart(now: now)
        let events = activities.flatMap { $0.events ?? [] }

        // The step someone said yes to comes first, otherwise the one that saves most.
        let options = BestStep.options(events: events, profile: .current, now: now)
        let accepted = UserDefaults.standard.data(forKey: StepCommitment.storageKey)
            .flatMap { try? JSONDecoder().decode(StepCommitment.self, from: $0) }
        let step = options.first { $0.kind == accepted?.kind } ?? options.first

        return WidgetSnapshot(
            budgetKg: stored > 0 ? stored : 115,
            days: logged.filter { $0.key >= start }.map { .init(date: $0.key, kg: $0.value) }.sorted { $0.date < $1.date },
            streak: last.map { calculateCurrentStreak(activities: activities, endingOn: $0) } ?? 0,
            lastLogged: last,
            step: step.map {
                .init(emoji: $0.kind.emoji, title: $0.kind.title,
                      saves: String(format: String(localized: "step.saves"), TripFormat.kg($0.savesKg)))
            }
        )
    }
}
