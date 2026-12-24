//
//  EmissionCatalog.swift
//  trackCO2
//

import Foundation

struct EmissionSource: Hashable {
    let name: String
    let year: String
    let url: URL

    private init(_ name: String, _ year: String, _ url: String) {
        self.name = name
        self.year = year
        self.url = URL(string: url)!
    }

    static let travel = EmissionSource("UK Government, Our World in Data", "2022", "https://ourworldindata.org/travel-carbon-footprint")
    static let food = EmissionSource("Poore & Nemecek, Our World in Data", "2018", "https://ourworldindata.org/environmental-impacts-of-food")
    static let electricity = EmissionSource("Ember, Our World in Data", "2025", "https://ourworldindata.org/grapher/carbon-intensity-electricity")
    static let average = EmissionSource("Global Carbon Project, Our World in Data", "2024", "https://ourworldindata.org/grapher/consumption-co2-per-capita")
    static let diet = EmissionSource("Scarborough et al.", "2014", "https://link.springer.com/article/10.1007/s10584-014-1169-1")
    static let streaming = EmissionSource("International Energy Agency", "2020", "https://www.iea.org/commentaries/the-carbon-footprint-of-streaming-video-fact-checking-the-headlines")

    static let all: [EmissionSource] = [travel, food, electricity, average, diet, streaming]
}

/// Where every default CO₂ value comes from.
///
/// Values are kg CO₂e per unit. A positive value is emitted. A negative value is *avoided* compared with
/// the usual alternative; it is shown separately and never subtracted from emissions.
enum EmissionCatalog {
    static let petrolKgPerKm = 0.17048
    static let dieselKgPerKm = 0.17082
    static let pluginHybridKgPerKm = 0.0684
    static let electricKWhPerKm = 0.20
    static let petrolKgPerLiter = 2.31
    static let dieselKgPerLiter = 2.68
    static let shortFlightKgPerKm = 0.15102
    static let longFlightKgPerKm = 0.14787

    /// The user's own car, shared between the people in it.
    static func carKgPerKm(profile: FootprintProfile) -> Double {
        let vehicle: Double
        switch profile.car {
        case .none, .petrol:
            vehicle = profile.car == .petrol
                ? profile.litersPer100Km.map { $0 / 100 * petrolKgPerLiter } ?? petrolKgPerKm
                : petrolKgPerKm
        case .diesel:
            vehicle = profile.litersPer100Km.map { $0 / 100 * dieselKgPerLiter } ?? dieselKgPerKm
        case .pluginHybrid:
            vehicle = pluginHybridKgPerKm
        case .electric:
            vehicle = electricKWhPerKm * profile.country.gridKg
        }
        return vehicle / Double(max(1, profile.passengers))
    }

    static func factor(for type: ActivityEmissionType, profile: FootprintProfile = .current) -> Double {
        switch type {
        case .car: return carKgPerKm(profile: profile)
        case .airplane: return shortFlightKgPerKm
        case .boat: return 0.01874
        case .motorcycle: return 0.11355
        case .bus: return 0.0965
        case .train: return 0.03549
        // Midpoint of beef-herd (99.48) and dairy-herd (33.30) beef.
        case .beef: return 66.4
        case .chicken: return 9.87
        case .vegetables: return 0.53
        case .rice: return 4.45
        case .dairy: return 3.15
        case .electricity: return profile.country.gridKg
        case .naturalGas: return 2.0
        case .streaming: return 0.036
        case .clothing: return 33
        case .solarEnergy: return -profile.country.gridKg
        case .walking, .biking: return -carKgPerKm(profile: profile)
        case .treePlanting: return -20
        case .recycling: return -0.5
        }
    }

    /// Defaults shipped up to 1.0.10, used to tell untouched values from edited ones.
    static func legacyFactor(for type: ActivityEmissionType) -> Double {
        switch type {
        case .car: return 0.15
        case .airplane: return 0.2
        case .boat, .motorcycle: return 0.1
        case .bus: return 0.08
        case .train: return 0.04
        case .beef: return 60
        case .chicken: return 6
        case .vegetables: return 1
        case .rice: return 4
        case .dairy: return 10
        case .electricity: return 0.53
        case .naturalGas: return 2
        case .solarEnergy: return -0.53
        case .streaming: return 0.036
        case .clothing: return 33
        case .walking, .biking: return -0.15
        case .treePlanting: return -20
        case .recycling: return -0.5
        }
    }

    /// nil means a rough rule of thumb without one citable source.
    static func source(for type: ActivityEmissionType) -> EmissionSource? {
        switch type {
        case .car, .airplane, .boat, .motorcycle, .bus, .train, .walking, .biking: return .travel
        case .beef, .chicken, .vegetables, .rice, .dairy: return .food
        case .electricity, .solarEnergy: return .electricity
        case .streaming: return .streaming
        case .naturalGas, .clothing, .treePlanting, .recycling: return nil
        }
    }
}
