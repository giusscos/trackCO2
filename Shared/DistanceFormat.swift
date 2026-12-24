//
//  DistanceFormat.swift
//  Shared by the app and the widget extension
//

import Foundation

/// Distances are stored in km and shown in the unit people use where they live.
enum DistanceFormat {
    static let kmPerMile = 1.609344

    static var usesMiles: Bool {
        Locale.current.measurementSystem != .metric
    }

    static func string(km: Double, usesMiles: Bool = DistanceFormat.usesMiles, locale: Locale = .current) -> String {
        let value = usesMiles ? km / kmPerMile : km
        let number = value.formatted(.number.precision(.fractionLength(value < 100 ? 1 : 0)).locale(locale))
        return number + (usesMiles ? " mi" : " km")
    }
}
