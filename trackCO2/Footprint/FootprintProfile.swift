//
//  FootprintProfile.swift
//  trackCO2
//

import Foundation

enum CarType: String, Codable, CaseIterable, Identifiable {
    case none, petrol, diesel, pluginHybrid, electric
    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return String(localized: "profile.car.none")
        case .petrol: return String(localized: "profile.car.petrol")
        case .diesel: return String(localized: "profile.car.diesel")
        case .pluginHybrid: return String(localized: "profile.car.pluginHybrid")
        case .electric: return String(localized: "profile.car.electric")
        }
    }

    /// Only these burn a fuel whose consumption the user can read off the dashboard.
    var usesLiters: Bool { self == .petrol || self == .diesel }
}

enum Diet: String, Codable, CaseIterable, Identifiable {
    case meatDaily, meatSome, vegetarian, vegan
    var id: String { rawValue }

    var title: String {
        switch self {
        case .meatDaily: return String(localized: "profile.diet.meatDaily")
        case .meatSome: return String(localized: "profile.diet.meatSome")
        case .vegetarian: return String(localized: "profile.diet.vegetarian")
        case .vegan: return String(localized: "profile.diet.vegan")
        }
    }

    var emoji: String {
        switch self {
        case .meatDaily: return "🥩"
        case .meatSome: return "🍗"
        case .vegetarian: return "🧀"
        case .vegan: return "🥕"
        }
    }

    /// kg CO₂e per day. Scarborough et al. 2014: high meat, low meat, vegetarian and vegan diets.
    var dailyKg: Double {
        switch self {
        case .meatDaily: return 7.19
        case .meatSome: return 4.67
        case .vegetarian: return 3.81
        case .vegan: return 2.89
        }
    }
}

enum Heating: String, Codable, CaseIterable, Identifiable {
    case gas, oil, electric, heatPump, district, wood
    var id: String { rawValue }

    var title: String {
        switch self {
        case .gas: return String(localized: "profile.heating.gas")
        case .oil: return String(localized: "profile.heating.oil")
        case .electric: return String(localized: "profile.heating.electric")
        case .heatPump: return String(localized: "profile.heating.heatPump")
        case .district: return String(localized: "profile.heating.district")
        case .wood: return String(localized: "profile.heating.wood")
        }
    }
}

/// What we know about the user's life. Stays on the device.
struct FootprintProfile: Codable, Equatable {
    var countryCode: String = CountryData.deviceDefault.code
    var car: CarType = .petrol
    var passengers: Int = 1
    /// L/100 km from the dashboard. nil uses the average for the fuel.
    var litersPer100Km: Double? = nil
    var carKmPerWeek: Double = 100
    var diet: Diet = .meatSome
    var heating: Heating = .gas
    var shortFlightsPerYear: Int = 1
    var longFlightsPerYear: Int = 0

    var country: CountryData { CountryData.find(countryCode) }

    private static let key = "footprintProfile"

    static var current: FootprintProfile {
        guard let data = UserDefaults.standard.data(forKey: key),
              let profile = try? JSONDecoder().decode(FootprintProfile.self, from: data) else {
            return FootprintProfile()
        }
        return profile
    }

    func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }
}

/// A yearly estimate from the profile. Deliberately coarse: it gives scale, not precision.
struct FootprintEstimate {
    enum Part: String, CaseIterable, Identifiable {
        case car, flights, food, home, goods
        var id: String { rawValue }

        var title: String {
            switch self {
            case .car: return String(localized: "estimate.car")
            case .flights: return String(localized: "estimate.flights")
            case .food: return String(localized: "estimate.food")
            case .home: return String(localized: "estimate.home")
            case .goods: return String(localized: "estimate.goods")
            }
        }

        var emoji: String {
            switch self {
            case .car: return "🚗"
            case .flights: return "✈️"
            case .food: return "🍽️"
            case .home: return "🏠"
            case .goods: return "🛍️"
            }
        }
    }

    /// kg CO₂e per year, largest first.
    let parts: [(part: Part, kg: Double)]

    var totalKg: Double { parts.reduce(0) { $0 + $1.kg } }
    var totalTonnes: Double { totalKg / 1000 }

    /// Share of the total that daily logging can capture (everything but goods and services).
    var trackableWeeklyKg: Double {
        parts.filter { $0.part != .goods }.reduce(0) { $0 + $1.kg } / 52
    }

    // Typical return distances.
    private static let shortReturnKm = 3_000.0
    private static let longReturnKm = 15_000.0
    // Rough per-person household use in Europe.
    private static let electricityKWh = 1_600.0
    private static let heatKWh = 4_500.0

    init(profile: FootprintProfile) {
        let grid = profile.country.gridKg
        let car = profile.car == .none
            ? 0
            : profile.carKmPerWeek * 52 * EmissionCatalog.carKgPerKm(profile: profile)
        let flights = Double(profile.shortFlightsPerYear) * Self.shortReturnKm * EmissionCatalog.shortFlightKgPerKm
            + Double(profile.longFlightsPerYear) * Self.longReturnKm * EmissionCatalog.longFlightKgPerKm

        let heatFactor: Double
        switch profile.heating {
        case .gas: heatFactor = 0.20
        case .oil: heatFactor = 0.27
        case .electric: heatFactor = grid
        case .heatPump: heatFactor = grid / 3
        case .district: heatFactor = 0.15
        case .wood: heatFactor = 0.03
        }
        let home = Self.electricityKWh * grid + Self.heatKWh * heatFactor
        // No questionnaire can measure this well, so take a quarter of the national average.
        let average = profile.country.averageTonnes ?? CountryData.europeanUnion.averageTonnes ?? 7
        let goods = average * 1000 * 0.25

        let food = profile.diet.dailyKg * 365
        let all: [(part: Part, kg: Double)] = [
            (part: .car, kg: car),
            (part: .flights, kg: flights),
            (part: .food, kg: food),
            (part: .home, kg: home),
            (part: .goods, kg: goods),
        ]
        parts = all.filter { $0.kg > 0 }.sorted { $0.kg > $1.kg }
    }

    /// Weekly budget: trackable emissions minus a cut, rounded to 5 kg.
    func weeklyBudget(cut: Double) -> Double {
        max(20, (trackableWeeklyKg * (1 - cut) / 5).rounded() * 5)
    }
}
