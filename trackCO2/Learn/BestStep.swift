//
//  BestStep.swift
//  trackCO2
//

import Foundation

/// One concrete thing to do this week, with an estimate of what it saves.
struct BestStep: Identifiable, Equatable {
    enum Kind: String, Codable, CaseIterable {
        case train, walk, share, beef, flight, gas

        var title: String { NSLocalizedString("step." + rawValue, comment: "") }

        var emoji: String {
            switch self {
            case .train: return "🚆"
            case .walk: return "🚲"
            case .share: return "🚗"
            case .beef: return "🫘"
            case .flight: return "🚄"
            case .gas: return "🌡️"
            }
        }

        /// Entries that show whether the step made a difference.
        var watched: Set<ActivityEmissionType> {
            switch self {
            case .train, .walk, .share: return [.car, .motorcycle]
            case .beef: return [.beef]
            case .flight: return [.airplane]
            case .gas: return [.naturalGas]
            }
        }
    }

    let kind: Kind
    let savesKg: Double
    var id: String { kind.rawValue }

    /// Steps that fit what was logged in the last two weeks, biggest saving first. Falls back to the profile for new users.
    static func options(events: [ActivityEvent], profile: FootprintProfile, now: Date = .now) -> [BestStep] {
        let start = Calendar.current.date(byAdding: .day, value: -14, to: now) ?? now
        let recent = events.filter { $0.createdAt >= start && $0.createdAt <= now && $0.quantity > 0 }
        func quantities(_ type: ActivityEmissionType) -> [Double] {
            recent.filter { $0.activity?.type == type }.map(\.quantity)
        }
        func mean(_ values: [Double]) -> Double { values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count) }
        func factor(_ type: ActivityEmissionType) -> Double { EmissionCatalog.factor(for: type, profile: profile) }

        var steps: [BestStep] = []
        let drives = quantities(.car)
        if !drives.isEmpty {
            let trip = mean(drives)
            if factor(.car) > factor(.train) {
                steps.append(.init(kind: .train, savesKg: trip * (factor(.car) - factor(.train))))
            }
            if profile.passengers == 1 {
                steps.append(.init(kind: .share, savesKg: trip * factor(.car) / 2))
            }
            if let short = drives.filter({ $0 <= 4 }).max() {
                steps.append(.init(kind: .walk, savesKg: short * factor(.car)))
            }
        }
        let beef = quantities(.beef)
        if !beef.isEmpty {
            steps.append(.init(kind: .beef, savesKg: mean(beef) * (factor(.beef) - factor(.chicken))))
        }
        let flights = quantities(.airplane).filter { $0 <= 1_500 }
        if !flights.isEmpty {
            steps.append(.init(kind: .flight, savesKg: mean(flights) * (factor(.airplane) - factor(.train))))
        }
        let gas = quantities(.naturalGas)
        if !gas.isEmpty {
            // About 7% less heating energy per degree.
            steps.append(.init(kind: .gas, savesKg: gas.reduce(0, +) / 2 * factor(.naturalGas) * 0.07))
        }

        if steps.isEmpty {
            if profile.diet == .meatDaily || profile.diet == .meatSome {
                steps.append(.init(kind: .beef, savesKg: 0.15 * (factor(.beef) - factor(.chicken))))
            }
            if profile.car != .none {
                steps.append(.init(kind: .share, savesKg: 20 * factor(.car) / 2))
            }
            if steps.isEmpty {
                steps.append(.init(kind: .gas, savesKg: 4_500.0 / 52 * 0.2 * 0.07))
            }
        }
        return steps.sorted { $0.savesKg > $1.savesKg }
    }
}

/// The step the user said yes to, and whether it worked a week later.
struct StepCommitment: Codable, Equatable {
    enum Result: Equatable {
        case running(until: Date)
        case worked(lessKg: Double)
        case noDrop
        case noData
    }

    static let storageKey = "stepCommitment"

    let kind: BestStep.Kind
    let startedAt: Date
    /// Emissions of the watched entries in the seven days before starting.
    let baselineKg: Double

    init(kind: BestStep.Kind, events: [ActivityEvent], now: Date = .now) {
        self.kind = kind
        startedAt = now
        baselineKg = Self.emitted(kind, events, from: now.addingTimeInterval(-7 * 86_400), to: now)
    }

    func result(events: [ActivityEvent], now: Date = .now) -> Result {
        let end = startedAt.addingTimeInterval(7 * 86_400)
        guard now >= end else { return .running(until: end) }
        // Without entries in both weeks a drop could just mean nothing was logged.
        let loggedAnything = events.contains { $0.createdAt > startedAt && $0.createdAt <= end }
        guard baselineKg > 0, loggedAnything else { return .noData }
        let after = Self.emitted(kind, events, from: startedAt, to: end)
        return after < baselineKg ? .worked(lessKg: baselineKg - after) : .noDrop
    }

    private static func emitted(_ kind: BestStep.Kind, _ events: [ActivityEvent], from: Date, to: Date) -> Double {
        events
            .filter { event in
                guard let type = event.activity?.type else { return false }
                return kind.watched.contains(type) && event.createdAt > from && event.createdAt <= to
            }
            .reduce(0) { $0 + $1.emittedKg }
    }
}
