//
//  TripActivityAttributes.swift
//  Shared by the app and the widget extension
//

import ActivityKit
import Foundation

struct TripActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var distanceKm: Double
        var emittedKg: Double
        var avoidedKg: Double
        var modeSymbol: String
        /// Localized by the app, so the extension needs no copy of the strings.
        var modeName: String
        var isFinished: Bool = false
    }

    var startedAt: Date
    var title: String
    var emittedLabel: String
    var avoidedLabel: String
}
