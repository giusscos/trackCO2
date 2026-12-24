//
//  WidgetSnapshot.swift
//  Shared by the app and the widget extension
//

import Foundation

/// What the widgets show. Written by the app into the shared App Group.
struct WidgetSnapshot: Codable, Equatable {
    static let appGroup = "group.giusscos.trackCO2"
    static let kind = "EmiWeekWidget"
    private static let key = "widgetSnapshot"

    struct Day: Codable, Equatable {
        let date: Date
        let kg: Double
    }

    struct Step: Codable, Equatable {
        let emoji: String
        let title: String
        let saves: String
    }

    var budgetKg: Double
    /// Logged days of the last week.
    var days: [Day]
    /// Days in a row up to the last logged day.
    var streak: Int
    var lastLogged: Date?
    var step: Step?

    static func load() -> WidgetSnapshot? {
        guard let data = UserDefaults(suiteName: appGroup)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults(suiteName: Self.appGroup)?.set(data, forKey: Self.key)
    }

    /// Sample for the widget gallery.
    static func sample(now: Date = .now) -> WidgetSnapshot {
        let today = Calendar.current.startOfDay(for: now)
        let days = [9.0, 4, 21, 6, 3, 8, 4].enumerated().map { index, kg in
            Day(date: Calendar.current.date(byAdding: .day, value: index - 6, to: today) ?? today, kg: kg)
        }
        return WidgetSnapshot(budgetKg: 115, days: days, streak: 5, lastLogged: today, step: nil)
    }
}

/// The snapshot as it stands on a given day, so the widget stays right after midnight without the app.
struct WidgetWeek {
    enum Streak: Equatable { case none, safe(Int), atRisk(Int) }

    /// Seven days, oldest first. The last one is today.
    let days: [WidgetSnapshot.Day]
    let budgetKg: Double
    let emittedKg: Double
    let streak: Streak
    let step: WidgetSnapshot.Step?

    init(_ snapshot: WidgetSnapshot, on date: Date, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: date)
        days = (0..<7).reversed().map { back in
            let day = calendar.date(byAdding: .day, value: -back, to: today) ?? today
            let kg = snapshot.days.filter { calendar.isDate($0.date, inSameDayAs: day) }.reduce(0) { $0 + $1.kg }
            return .init(date: day, kg: kg)
        }
        budgetKg = snapshot.budgetKg
        emittedKg = days.reduce(0) { $0 + $1.kg }
        step = snapshot.step
        let gap = snapshot.lastLogged.flatMap {
            calendar.dateComponents([.day], from: calendar.startOfDay(for: $0), to: today).day
        }
        switch gap {
        case 0 where snapshot.streak > 0: streak = .safe(snapshot.streak)
        case 1 where snapshot.streak > 0: streak = .atRisk(snapshot.streak)
        default: streak = .none
        }
    }

    var isEmpty: Bool { emittedKg == 0 && streak == .none }
    /// Only when it shows as at least 1 kg over.
    var isOver: Bool { emittedKg - budgetKg >= 0.5 }
    /// Kilograms left, or over the budget.
    var differenceKg: Double { abs(budgetKg - emittedKg) }
    var progress: Double { budgetKg > 0 ? min(1, emittedKg / budgetKg) : 0 }
    var score: Double { budgetKg > 0 ? min(1, max(0, 1 - emittedKg / budgetKg / 2)) : 0 }
    var dailyBudget: Double { budgetKg / 7 }
}
