//
//  CountryData.swift
//  trackCO2
//

import Foundation

/// National values used to localize estimates.
///
/// - Electricity: life-cycle carbon intensity, 2025 (2024 for Iceland). Ember and Energy Institute, via Our World in Data.
/// - Average: consumption-based CO₂ per person (includes imported goods), 2024. Global Carbon Project, via Our World in Data.
struct CountryData: Identifiable, Hashable {
    /// ISO 3166-1 alpha-2 code.
    let code: String
    /// g CO₂e per kWh.
    let gridGrams: Double
    /// Tonnes of CO₂ per person per year; nil when no usable figure exists.
    let averageTonnes: Double?

    var id: String { code }
    var gridKg: Double { gridGrams / 1000 }

    var name: String {
        code == Self.europeanUnion.code
            ? String(localized: "country.eu")
            : Locale.current.localizedString(forRegionCode: code) ?? code
    }

    var flag: String {
        code.unicodeScalars.compactMap { UnicodeScalar(127_397 + $0.value) }.map(String.init).joined()
    }

    static let europeanUnion = CountryData(code: "EU", gridGrams: 209.9, averageTonnes: 7.24)

    static let all: [CountryData] = [
        .init(code: "AT", gridGrams: 116.91, averageTonnes: 8.21),
        .init(code: "BE", gridGrams: 149.82, averageTonnes: 16.75),
        .init(code: "BG", gridGrams: 275.55, averageTonnes: 5.12),
        .init(code: "HR", gridGrams: 158.50, averageTonnes: 6.11),
        .init(code: "CY", gridGrams: 489.00, averageTonnes: 6.24),
        .init(code: "CZ", gridGrams: 401.46, averageTonnes: 8.82),
        .init(code: "DK", gridGrams: 114.41, averageTonnes: 8.00),
        .init(code: "EE", gridGrams: 319.15, averageTonnes: 8.92),
        .init(code: "FI", gridGrams: 57.47, averageTonnes: 8.23),
        .init(code: "FR", gridGrams: 41.44, averageTonnes: 5.99),
        .init(code: "DE", gridGrams: 329.65, averageTonnes: 8.94),
        .init(code: "GR", gridGrams: 315.09, averageTonnes: 6.83),
        .init(code: "HU", gridGrams: 163.02, averageTonnes: 5.78),
        .init(code: "IS", gridGrams: 27.82, averageTonnes: nil),
        .init(code: "IE", gridGrams: 256.54, averageTonnes: 7.41),
        .init(code: "IT", gridGrams: 284.78, averageTonnes: 7.06),
        .init(code: "LV", gridGrams: 138.76, averageTonnes: 6.99),
        .init(code: "LT", gridGrams: 138.36, averageTonnes: 7.11),
        .init(code: "LU", gridGrams: 123.38, averageTonnes: 10.75),
        // Malta's published consumption figure (26 t) is distorted by trade through its ports.
        .init(code: "MT", gridGrams: 484.02, averageTonnes: nil),
        .init(code: "NL", gridGrams: 253.56, averageTonnes: 8.42),
        .init(code: "NO", gridGrams: 28.11, averageTonnes: 6.88),
        .init(code: "PL", gridGrams: 588.60, averageTonnes: 7.20),
        .init(code: "PT", gridGrams: 127.91, averageTonnes: 4.49),
        .init(code: "RO", gridGrams: 250.75, averageTonnes: 4.02),
        .init(code: "SK", gridGrams: 94.85, averageTonnes: 6.19),
        .init(code: "SI", gridGrams: 183.29, averageTonnes: 9.33),
        .init(code: "ES", gridGrams: 153.60, averageTonnes: 5.39),
        .init(code: "SE", gridGrams: 35.26, averageTonnes: 5.96),
        .init(code: "CH", gridGrams: 39.22, averageTonnes: 13.07),
        .init(code: "GB", gridGrams: 217.41, averageTonnes: 7.15),
        .init(code: "US", gridGrams: 384.40, averageTonnes: 15.77),
        .init(code: "CA", gridGrams: 190.72, averageTonnes: 13.17),
        .init(code: "MX", gridGrams: 474.02, averageTonnes: 4.39),
        .init(code: "BR", gridGrams: 109.95, averageTonnes: 2.26),
        .init(code: "AU", gridGrams: 525.18, averageTonnes: 13.82),
        europeanUnion,
    ]

    static func find(_ code: String) -> CountryData {
        all.first { $0.code == code } ?? europeanUnion
    }

    static var deviceDefault: CountryData {
        find(Locale.current.region?.identifier ?? "EU")
    }

    static var sortedByName: [CountryData] {
        all.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }
}
