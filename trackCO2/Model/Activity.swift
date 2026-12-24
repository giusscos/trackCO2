//
//  Activity.swift
//  trackCO2
//
//  Created by Giuseppe Cosenza on 29/06/25.
//

import Foundation
import SwiftData

/// Ready-to-log activities with sourced values for the user's country and car.
var defaultActivities: [Activity] {
    let profile = FootprintProfile.current
    return ActivityEmissionType.allCases.map { type in
        Activity(
            type: type,
            name: type.localizedDefaultName,
            quantityUnit: type.quantityUnit,
            emissionUnit: .kgCO2e,
            co2Emission: EmissionCatalog.factor(for: type, profile: profile)
        )
    }
}

@Model
class Activity {
    var id: UUID = UUID()
    var type: ActivityEmissionType = ActivityEmissionType.car
    var name: String = ""
    var activityDescription: String = ""
    var quantityUnit: QuantityUnit = QuantityUnit.km
    var emissionUnit: EmissionUnit = EmissionUnit.kgCO2e
    var co2Emission: Double = 0.0 // kg per unit; negative means avoided, see EmissionCatalog
    var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade) var events: [ActivityEvent]?

    init(type: ActivityEmissionType = .car, name: String, activityDescription: String = "", quantityUnit: QuantityUnit = .km, emissionUnit: EmissionUnit = .kgCO2e, co2Emission: Double = 0.0, createdAt: Date = Date()) {
        self.type = type
        self.name = name
        self.activityDescription = activityDescription
        self.quantityUnit = quantityUnit
        self.emissionUnit = emissionUnit
        self.co2Emission = co2Emission
        self.createdAt = createdAt
    }

    /// Localized name for display. Default activities are stored by key and resolved at runtime.
    var displayName: String {
        if ActivityEmissionType.isKnownDefaultName(name, for: type) {
            return type.localizedDefaultName
        }
        return name
    }
}

enum EmissionUnit: String, CaseIterable, Codable {
    case kgCO2e = "kgCO2e"
    case gCO2e = "gCO2e"

    var id: String {
        self.rawValue
    }
}

enum QuantityUnit: String, CaseIterable, Codable {
    case km = "km"
    case kg = "kg"
    case kWh = "kWh"
    case tree = "tree"
    case steps = "steps"
    case m3 = "m³"
    case hour = "h"
    case item = "item"

    var id: String {
        self.rawValue
    }
}

enum ActivityEmissionType: String, CaseIterable, Identifiable, Codable {
    // CO2 In — Transport
    case car = "Car"
    case airplane = "Airplane"
    case boat = "Boat"
    case motorcycle = "Motorcycle"
    case bus = "Bus"
    case train = "Train"

    // CO2 In — Food
    case beef = "Beef"
    case chicken = "Chicken"
    case vegetables = "Vegetables"
    case rice = "Rice"
    case dairy = "Dairy"

    // CO2 In — Energy
    case electricity = "Electricity"
    case naturalGas = "Natural Gas"

    // CO2 In — Digital
    case streaming = "Streaming"

    // CO2 In — Consumer
    case clothing = "Clothing"

    // CO2 Out
    case solarEnergy = "Solar Energy"
    case walking = "Walking"
    case biking = "Biking"
    case treePlanting = "Tree Planting"
    case recycling = "Recycling"

    var id: String { rawValue }

    var emoji: String {
        switch self {
        case .car: return "🚗"
        case .airplane: return "✈️"
        case .boat: return "⛵"
        case .motorcycle: return "🏍️"
        case .bus: return "🚌"
        case .train: return "🚆"

        case .beef: return "🥩"
        case .chicken: return "🍗"
        case .vegetables: return "🥕"
        case .rice: return "🍚"
        case .dairy: return "🧀"

        case .electricity: return "⚡️"
        case .naturalGas: return "🔥"

        case .streaming: return "📺"

        case .clothing: return "👕"

        case .solarEnergy: return "☀️"
        case .walking: return "🚶"
        case .biking: return "🚲"
        case .treePlanting: return "🌳"
        case .recycling: return "♻️"
        }
    }

    var isCO2Reducing: Bool {
        switch self {
        case .walking, .biking, .treePlanting, .recycling, .solarEnergy:
            return true
        default:
            return false
        }
    }

    var quantityUnit: QuantityUnit {
        switch self {
        case .car, .airplane, .boat, .motorcycle, .bus, .train, .walking, .biking:
            return .km
        case .beef, .chicken, .vegetables, .rice, .dairy, .recycling:
            return .kg
        case .electricity, .solarEnergy:
            return .kWh
        case .treePlanting:
            return .tree
        case .naturalGas:
            return .m3
        case .streaming:
            return .hour
        case .clothing:
            return .item
        }
    }

    /// English localization key used as the canonical stored name for default activities.
    var defaultNameKey: String {
        switch self {
        case .car: return "Car Travel"
        case .airplane: return "Airplane Flight"
        case .boat: return "Boat Trip"
        case .motorcycle: return "Motorcycle Ride"
        case .bus: return "Bus Travel"
        case .train: return "Train Travel"
        case .beef: return "Beef Consumption"
        case .chicken: return "Chicken Consumption"
        case .vegetables: return "Vegetable Consumption"
        case .rice: return "Rice Consumption"
        case .dairy: return "Dairy Consumption"
        case .electricity: return "Electricity Usage"
        case .naturalGas: return "Natural Gas Usage"
        case .streaming: return "Streaming"
        case .clothing: return "Clothing Purchase"
        case .solarEnergy: return "Solar Energy"
        case .walking: return "Walking"
        case .biking: return "Biking"
        case .treePlanting: return "Tree Planting"
        case .recycling: return "Recycling"
        }
    }

    var localizedDefaultName: String {
        String(localized: String.LocalizationValue(defaultNameKey))
    }

    private static let supportedLocales = ["en", "en-GB", "en-CA", "da", "de", "es", "fi", "fr", "it", "nb", "nl", "pl", "pt", "pt-BR", "sv"]

    static func isKnownDefaultName(_ name: String, for type: ActivityEmissionType) -> Bool {
        if name == type.defaultNameKey { return true }
        for locale in supportedLocales {
            guard let path = Bundle.main.path(forResource: locale, ofType: "lproj"),
                  let bundle = Bundle(path: path) else { continue }
            let localized = bundle.localizedString(forKey: type.defaultNameKey, value: nil, table: nil)
            if localized == name { return true }
        }
        return false
    }
}
