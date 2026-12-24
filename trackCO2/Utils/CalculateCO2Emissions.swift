//
//  CalculateCO2Emissions.swift
//  trackCO2
//
//  Created by Giuseppe Cosenza on 02/07/25.
//

import Foundation

func calculateCO2Totals(activities: [Activity]) -> (consumption: Double, compensation: Double) {
    var totalConsumption: Double = 0.0
    var totalCompensation: Double = 0.0

    for activity in activities {
        guard let events = activity.events else { continue }
        for event in events {
            let emission = event.signedKg

            if emission > .zero {
                totalConsumption += emission
            } else if emission < .zero {
                totalCompensation += abs(emission)
            }
        }
    }

    return (consumption: totalConsumption, compensation: totalCompensation)
}

func findMostUsedActivity(activities: [Activity]) -> Activity? {
    let activitiesWithEvents = activities.filter { ($0.events?.count ?? 0) > 0 }
    guard !activitiesWithEvents.isEmpty else { return nil }
    return activitiesWithEvents.max(by: { ($0.events?.count ?? 0) < ($1.events?.count ?? 0) })
}

func calculateWeeklyUsage(activity: Activity) -> Double {
    guard let events = activity.events else { return 0.0 }

    let calendar = Calendar.current
    let now = Date()
    let oneWeekAgo = calendar.date(byAdding: .day, value: -7, to: now) ?? now

    let weeklyEvents = events.filter { event in
        event.createdAt >= oneWeekAgo && event.createdAt <= now
    }

    return weeklyEvents.reduce(0.0) { total, event in
        total + event.quantity
    }
}

func hasEnoughDataForTrends(activity: Activity) -> Bool {
    guard let events = activity.events, !events.isEmpty else { return false }

    let calendar = Calendar.current
    let now = Date()
    let fiveDaysAgo = calendar.date(byAdding: .day, value: -5, to: now) ?? now

    let recentEvents = events.filter { event in
        event.createdAt >= fiveDaysAgo && event.createdAt <= now
    }

    let uniqueDays = Set(recentEvents.map { event in
        calendar.startOfDay(for: event.createdAt)
    })

    return uniqueDays.count >= 5
}

/// The last seven days, counted as whole days and including today, so totals match the daily bars.
func weekStart(now: Date = .now) -> Date {
    let today = Calendar.current.startOfDay(for: now)
    return Calendar.current.date(byAdding: .day, value: -6, to: today) ?? today
}

/// Emissions of the last seven days, in kg.
func calculateWeeklyEmitted(activities: [Activity], now: Date = .now) -> Double {
    let start = weekStart(now: now)
    let end = Calendar.current.date(byAdding: .day, value: 7, to: start) ?? now
    return activities
        .flatMap { $0.events ?? [] }
        .filter { $0.createdAt >= start && $0.createdAt < end }
        .reduce(0) { $0 + $1.emittedKg }
}

/// Mood from 0 to 1, based on the last seven days against the weekly budget. Avoided CO₂ never cancels emissions.
func calculateWeeklyCO2Health(activities: [Activity], budget: Double? = nil) -> Double {
    let start = weekStart()
    guard activities.contains(where: { ($0.events ?? []).contains { $0.createdAt >= start } }) else { return 0.5 }
    let stored = UserDefaults.standard.double(forKey: "weeklyBudgetKg")
    let limit = budget ?? (stored > 0 ? stored : 115)
    return healthScore(emitted: calculateWeeklyEmitted(activities: activities), budget: limit)
}

/// 1 with nothing emitted, 0.5 on budget, 0 at twice the budget.
func healthScore(emitted: Double, budget: Double) -> Double {
    guard budget > 0 else { return 0 }
    return min(1, max(0, 1 - emitted / budget / 2))
}

func hasAnyTrendsData(activities: [Activity]) -> Bool {
    return activities.contains { activity in
        calculateWeeklyUsage(activity: activity) > 0 && hasEnoughDataForTrends(activity: activity)
    }
}

/// Days in a row with at least one entry, ending today unless told otherwise.
func calculateCurrentStreak(activities: [Activity], endingOn end: Date = .now) -> Int {
    let calendar = Calendar.current
    let days = dailyEmissions(activities: activities)
    var streak = 0
    var day = calendar.startOfDay(for: end)
    while days[day] != nil {
        streak += 1
        guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
        day = calendar.startOfDay(for: previous)
    }
    return streak
}

/// CO₂ emitted (kg) per logged day, keyed by the start of the day. Reads every entry once.
func dailyEmissions(activities: [Activity]) -> [Date: Double] {
    let calendar = Calendar.current
    var days: [Date: Double] = [:]
    // Entries come in runs of the same day, so remember the last day instead of asking the calendar each time.
    var current: DateInterval?
    for event in activities.flatMap({ $0.events ?? [] }) {
        let date = event.createdAt
        if current == nil || date < current!.start || date >= current!.end {
            current = calendar.dateInterval(of: .day, for: date)
        }
        if let start = current?.start { days[start, default: 0] += event.emittedKg }
    }
    return days
}
