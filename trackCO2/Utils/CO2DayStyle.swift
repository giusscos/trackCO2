//
//  CO2DayStyle.swift
//  trackCO2
//

import SwiftUI

/// Color and glyph for one day, judged against a seventh of the weekly budget.
struct CO2DayStyle {
    let color: Color
    let glyph: String?
    let accessibilityLabel: String

    static var dailyBudget: Double {
        let weekly = UserDefaults.standard.double(forKey: "weeklyBudgetKg")
        return (weekly > 0 ? weekly : 115) / 7
    }

    static func style(for emitted: Double?) -> CO2DayStyle {
        guard let emitted else {
            return CO2DayStyle(color: Color.secondary.opacity(0.12), glyph: nil, accessibilityLabel: String(localized: "No data"))
        }
        switch emitted / dailyBudget {
        case ..<0.35:
            return CO2DayStyle(color: Color.green.opacity(0.85), glyph: "🌳", accessibilityLabel: String(localized: "day.wellUnder"))
        case ..<0.75:
            return CO2DayStyle(color: Color.green.opacity(0.40), glyph: "🌿", accessibilityLabel: String(localized: "day.under"))
        case ...1:
            return CO2DayStyle(color: Color.yellow.opacity(0.30), glyph: "🌱", accessibilityLabel: String(localized: "day.near"))
        case ..<1.75:
            return CO2DayStyle(color: Color.orange.opacity(0.45), glyph: "☁️", accessibilityLabel: String(localized: "day.over"))
        default:
            return CO2DayStyle(color: Color.red.opacity(0.70), glyph: "💨", accessibilityLabel: String(localized: "day.farOver"))
        }
    }

    /// Legend sample values from better to worse.
    static var legendSamples: [Double] { [0, 0.5, 0.9, 1.4, 2].map { $0 * dailyBudget } }
}
