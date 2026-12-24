//
//  TripMeter.swift
//  trackCO2
//

import CoreLocation
import Foundation

/// How the phone is moving. Sensors can't tell a car from a bus or a train, so those share one mode until the user says which.
enum TripMode: String, Codable, CaseIterable {
    case walk, bike, vehicle
}

/// Turns raw location fixes into distance per mode. Pure logic, so it can be tested without a device.
struct TripMeter: Codable, Equatable {
    struct Fix: Codable, Equatable {
        var latitude: Double
        var longitude: Double
        /// Meters; negative means invalid.
        var accuracy: Double
        /// m/s; negative means unknown.
        var speed: Double
        var time: Date
    }

    static let maxAccuracy = 65.0
    /// Faster than any train; anything above is a GPS jump.
    static let maxSpeed = 100.0

    private(set) var meters: [TripMode: Double] = [:]
    private(set) var seconds: [TripMode: Double] = [:]
    private(set) var mode: TripMode = .walk
    private(set) var first: Fix?
    private(set) var last: Fix?

    var totalMeters: Double { meters.values.reduce(0, +) }
    func km(_ mode: TripMode) -> Double { (meters[mode] ?? 0) / 1000 }

    /// - Parameter detected: mode from the motion sensors, or nil to fall back to speed.
    /// - Returns: true when distance was added.
    @discardableResult
    mutating func add(_ fix: Fix, detected: TripMode?) -> Bool {
        guard fix.accuracy >= 0, fix.accuracy <= Self.maxAccuracy else { return false }
        guard let previous = last else {
            first = fix
            last = fix
            if let detected { mode = detected }
            return false
        }
        let elapsed = fix.time.timeIntervalSince(previous.time)
        guard elapsed > 0 else { return false }

        let distance = CLLocation(latitude: previous.latitude, longitude: previous.longitude)
            .distance(from: CLLocation(latitude: fix.latitude, longitude: fix.longitude))
        // Standing still still jitters by a few meters; wait until the move is larger than the noise.
        guard distance >= max(8, fix.accuracy * 0.5) else { return false }
        guard distance / elapsed <= Self.maxSpeed else { return false }

        mode = detected ?? Self.mode(forSpeed: fix.speed >= 0 ? fix.speed : distance / elapsed)
        meters[mode, default: 0] += distance
        seconds[mode, default: 0] += elapsed
        last = fix
        return true
    }

    static func mode(forSpeed speed: Double) -> TripMode {
        switch speed {
        case ..<2.7: return .walk
        case ..<7.5: return .bike
        default: return .vehicle
        }
    }
}

/// Decides from recent motion history whether someone is in a vehicle right now.
enum DriveDetector {
    struct Sample: Equatable {
        var isDriving: Bool
        var isMovingOtherwise: Bool
        var isConfident: Bool
    }

    /// m/s, about 30 km/h: faster than almost any bike ride.
    static let drivingSpeed = 8.5
    /// Shorter automatic trips are likely noise.
    static let minimumKm = 1.0

    /// The latest confident movement counts. Standing at a light doesn't end a drive.
    static func isDriving(_ samples: [Sample]) -> Bool {
        samples.last { $0.isConfident && ($0.isDriving || $0.isMovingOtherwise) }?.isDriving ?? false
    }
}

/// Remembers which vehicle was used on a route. Coordinates are rounded to about 500 m and stay on the device.
struct RouteMemory {
    private let key = "tripRouteVehicles"
    var defaults: UserDefaults = .standard

    static func routeKey(from a: TripMeter.Fix, to b: TripMeter.Fix) -> String {
        func cell(_ f: TripMeter.Fix) -> String {
            "\(Int((f.latitude / 0.005).rounded())):\(Int((f.longitude / 0.005).rounded()))"
        }
        return [cell(a), cell(b)].sorted().joined(separator: "|")
    }

    func vehicle(from a: TripMeter.Fix, to b: TripMeter.Fix) -> ActivityEmissionType? {
        let all = defaults.dictionary(forKey: key) as? [String: String]
        return all?[Self.routeKey(from: a, to: b)].flatMap(ActivityEmissionType.init(rawValue:))
    }

    func remember(_ vehicle: ActivityEmissionType, from a: TripMeter.Fix, to b: TripMeter.Fix) {
        var all = defaults.dictionary(forKey: key) as? [String: String] ?? [:]
        all[Self.routeKey(from: a, to: b)] = vehicle.rawValue
        defaults.set(all, forKey: key)
    }
}
