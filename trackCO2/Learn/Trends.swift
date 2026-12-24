//
//  Trends.swift
//  trackCO2
//

import Foundation

/// How one activity changed: the last seven days against the average week before that.
struct ActivityTrend: Identifiable {
    enum Change: Equatable {
        case new, same
        case more(Double)
        case less(Double)
    }

    let activity: Activity
    /// Kilograms per rolling week, oldest first. The last one ends now.
    let weeks: [Double]
    let usual: Double?
    var id: UUID { activity.id }
    var current: Double { weeks.last ?? 0 }

    var change: Change {
        guard let usual, usual > 0 else { return .new }
        let difference = current - usual
        if abs(difference) < max(0.1, usual * 0.1) { return .same }
        return difference > 0 ? .more(difference) : .less(-difference)
    }

    /// Up to four earlier weeks count, but only weeks since the first entry, so new users get a fair comparison.
    static func all(activities: [Activity], now: Date = .now) -> [ActivityTrend] {
        let week: TimeInterval = 7 * 86_400
        guard let first = activities.flatMap({ $0.events ?? [] }).map(\.createdAt).min() else { return [] }
        let history = min(4, Int(now.timeIntervalSince(first) / week))
        return activities.compactMap { activity -> ActivityTrend? in
            var weeks = Array(repeating: 0.0, count: 8)
            for event in activity.events ?? [] {
                let age = now.timeIntervalSince(event.createdAt)
                guard age >= 0, age < 8 * week else { continue }
                weeks[7 - Int(age / week)] += abs(event.signedKg)
            }
            let usual = history > 0 ? weeks.dropLast().suffix(history).reduce(0, +) / Double(history) : nil
            guard weeks.last! > 0 || (usual ?? 0) > 0 else { return nil }
            return ActivityTrend(activity: activity, weeks: weeks, usual: usual)
        }
        .sorted { $0.impact > $1.impact }
    }

    private var impact: Double { max(current, usual ?? 0) }

    /// Rising emissions with something practical to do about them, biggest rise first.
    static func worthATip(_ trends: [ActivityTrend]) -> [ActivityTrend] {
        func rise(_ trend: ActivityTrend) -> Double { if case .more(let kg) = trend.change { return kg } else { return 0 } }
        let rising = trends.filter { rise($0) >= 0.5 && TrendIdeas.goal(for: $0.activity.type) != nil }
        return Array(rising.sorted { rise($0) > rise($1) }.prefix(2))
    }
}

/// Checked goals and ideas per activity. Activities without a useful one get no written tip.
enum TrendIdeas {
    static func goal(for type: ActivityEmissionType) -> (goal: String, ideas: String)? {
        switch type {
        case .car, .motorcycle:
            return ("drive a little less next week", "pick the trip repeated most and take the train or bus once; walk or cycle the shortest one; combine errands in one trip; share a ride with a colleague or neighbour")
        case .airplane:
            return ("replace a future short flight", "look for a direct or night train; choose a closer destination; combine two short trips into one longer stay")
        case .beef:
            return ("eat beef a little less often next week", "use beans or lentils in chilli, ragù or burgers; use chicken in stir-fries or stews; plan the meals before shopping; keep beef for a special meal")
        case .dairy:
            return ("use a little less dairy next week", "try soy or oat drink in coffee or cereal; swap a cheese meal for hummus or beans; buy only what will be used")
        case .electricity:
            return ("use a little less electricity next week", "wash clothes at a low temperature; run only full loads; air-dry the laundry; switch off devices on standby; cook with a lid on the pot")
        case .naturalGas:
            return ("use a little less heating next week", "lower the thermostat by one degree; lower it more at night; close doors of unused rooms; keep radiators free of furniture")
        case .clothing:
            return ("buy fewer new clothes", "repair something first; look for second-hand; wait a few days before buying; swap with friends")
        default:
            return nil
        }
    }
}
