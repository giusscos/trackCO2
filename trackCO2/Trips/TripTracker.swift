//
//  TripTracker.swift
//  trackCO2
//

import ActivityKit
import CoreLocation
import CoreMotion
import Foundation
import SwiftData
import UIKit
import UserNotifications

/// Records one trip at a time, started and stopped by the user. Keeps running with the screen locked.
@MainActor
@Observable
final class TripTracker: NSObject {
    static let shared = TripTracker()
    static let vehicles: [ActivityEmissionType] = [.car, .bus, .train, .motorcycle]

    enum Phase: String, Codable { case idle, tracking, review }

    struct Leg: Identifiable {
        let type: ActivityEmissionType
        let km: Double
        let seconds: Double
        var id: String { type.rawValue }
        var signedKg: Double { km * EmissionCatalog.factor(for: type) }
    }

    private struct Saved: Codable {
        var phase: Phase
        var meter: TripMeter
        var startedAt: Date
        var vehicle: String
        var isAutomatic: Bool?
    }

    private(set) var phase: Phase = .idle
    private(set) var meter = TripMeter()
    private(set) var startedAt = Date.now
    private(set) var locationDenied = false
    /// Trips that start by themselves need "Always" location; without it the Trips tab points to Settings.
    private(set) var needsAlways = false
    private(set) var detectsDrives = UserDefaults.standard.bool(forKey: TripTracker.autoKey)
    private(set) var isAutomatic = false
    var vehicle: ActivityEmissionType = .car {
        didSet { if phase != .idle { persist(); pushLiveActivity(force: true) } }
    }

    private let manager = CLLocationManager()
    private let motion = CMMotionActivityManager()
    private let memory = RouteMemory()
    private var detected: TripMode?
    private var activity: ActivityKit.Activity<TripActivityAttributes>?
    private var lastPush = Date.distantPast
    private var lastMovement = Date.now
    private var wantsStart = false

    private let savedKey = "currentTrip"
    private let vehicleKey = "lastTripVehicle"
    private static let autoKey = "detectsDrives"
    private var idleLimit: TimeInterval { isAutomatic ? 5 * 60 : 20 * 60 }
    /// Automatic trips end when the driving ends, so a walk afterwards doesn't keep the GPS on.
    private var lastDriving = Date.now
    private var wantsAlways = false
    private var isCheckingDrive = false
    private var idleCheck: Task<Void, Never>?

    private override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.activityType = .otherNavigation
        manager.pausesLocationUpdatesAutomatically = false
        restore()
        updateDriveDetection()
    }

    // MARK: Results

    var legs: [Leg] {
        TripMode.allCases.compactMap { mode in
            let km = meter.km(mode)
            guard km >= 0.05 else { return nil }
            return Leg(type: type(for: mode), km: km, seconds: meter.seconds[mode] ?? 0)
        }
    }

    var distanceKm: Double { meter.totalMeters / 1000 }
    var emittedKg: Double { amounts.reduce(0) { $0 + max(0, $1) } }
    var avoidedKg: Double { amounts.reduce(0) { $0 + max(0, -$1) } }
    /// Live totals count every meter; the review shows exactly what will be saved.
    private var amounts: [Double] { phase == .review ? legs.map(\.signedKg) : TripMode.allCases.map(signedKg) }
    var hasVehicleLeg: Bool { meter.km(.vehicle) >= 0.05 }
    var currentType: ActivityEmissionType { type(for: meter.mode) }

    private func type(for mode: TripMode) -> ActivityEmissionType {
        switch mode {
        case .walk: return .walking
        case .bike: return .biking
        case .vehicle: return vehicle
        }
    }

    private func signedKg(_ mode: TripMode) -> Double {
        meter.km(mode) * EmissionCatalog.factor(for: type(for: mode))
    }

    // MARK: Control

    func start() {
        guard phase == .idle else { return }
        locationDenied = false
        switch manager.authorizationStatus {
        case .notDetermined:
            wantsStart = true
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            locationDenied = true
        default:
            begin()
        }
    }

    // MARK: Automatic drives

    func setDetectsDrives(_ on: Bool) {
        needsAlways = false
        detectsDrives = on
        UserDefaults.standard.set(on, forKey: Self.autoKey)
        guard on else { updateDriveDetection(); return }
        // Asks for motion access now, while the app is open.
        motion.queryActivityStarting(from: .now.addingTimeInterval(-60), to: .now, to: .main) { _, _ in }
        Task { await NotificationManager.shared.requestTripAlerts() }
        switch manager.authorizationStatus {
        case .authorizedAlways:
            updateDriveDetection()
        case .denied, .restricted:
            needsAlways = true
        default:
            wantsAlways = true
            manager.requestAlwaysAuthorization()
            // iOS shows this question only once. If nothing changes, point to Settings.
            Task {
                try? await Task.sleep(for: .seconds(1))
                if wantsAlways, UIApplication.shared.applicationState == .active, manager.authorizationStatus != .authorizedAlways {
                    needsAlways = true
                }
            }
        }
    }

    /// iOS wakes the app after roughly 500 m of movement, even when it isn't running.
    private func updateDriveDetection() {
        if detectsDrives, manager.authorizationStatus == .authorizedAlways {
            wantsAlways = false
            needsAlways = false
            manager.startMonitoringSignificantLocationChanges()
        } else {
            manager.stopMonitoringSignificantLocationChanges()
        }
    }

    private func checkForDrive(_ location: CLLocation) {
        guard detectsDrives, phase == .idle, !isCheckingDrive, abs(location.timestamp.timeIntervalSinceNow) < 120 else { return }
        if location.speed >= DriveDetector.drivingSpeed { begin(automatic: true); return }
        guard CMMotionActivityManager.isActivityAvailable() else { return }
        isCheckingDrive = true
        motion.queryActivityStarting(from: .now.addingTimeInterval(-10 * 60), to: .now, to: .main) { [weak self] activities, _ in
            let samples = (activities ?? []).map {
                DriveDetector.Sample(
                    isDriving: $0.automotive, isMovingOtherwise: $0.walking || $0.running || $0.cycling,
                    isConfident: $0.confidence != .low
                )
            }
            MainActor.assumeIsolated {
                guard let self else { return }
                self.isCheckingDrive = false
                if self.phase == .idle, DriveDetector.isDriving(samples) { self.begin(automatic: true) }
            }
        }
    }

    /// Saves without asking, because nobody may open the app between two drives. The vehicle can be changed later.
    private func finishAutomatic() {
        let km = distanceKm, kg = emittedKg
        guard hasVehicleLeg, km >= DriveDetector.minimumKm else { discard(); return }
        if phase == .tracking { stop() }
        save(in: AppDatabase.container.mainContext)
        NotificationManager.shared.tripSaved(distance: DistanceFormat.string(km: km), kg: TripFormat.kg(kg))
    }

    private func begin(automatic: Bool = false) {
        wantsStart = false
        isAutomatic = automatic
        lastDriving = .now
        meter = TripMeter()
        detected = nil
        startedAt = .now
        lastMovement = .now
        vehicle = UserDefaults.standard.string(forKey: vehicleKey).flatMap(ActivityEmissionType.init(rawValue:))
            ?? (FootprintProfile.current.car == .none ? .bus : .car)
        phase = .tracking
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = true
        manager.startUpdatingLocation()
        startMotion()
        startLiveActivity()
        watchForIdle()
        persist()
    }

    func stop() {
        guard phase == .tracking else { return }
        stopSensors()
        endLiveActivity()
        guard !legs.isEmpty else { reset(); return }
        if hasVehicleLeg, let first = meter.first, let last = meter.last, let known = memory.vehicle(from: first, to: last) {
            vehicle = known
        }
        phase = .review
        persist()
    }

    /// The person's own activity of that type, or a new default one.
    static func activity(for type: ActivityEmissionType, in context: ModelContext) -> Activity {
        let own = ((try? context.fetch(FetchDescriptor<Activity>())) ?? []).filter { $0.type == type }
        if let match = own.first(where: { ActivityEmissionType.isKnownDefaultName($0.name, for: type) }) ?? own.first { return match }
        let new = Activity(type: type, name: type.defaultNameKey, quantityUnit: .km, co2Emission: EmissionCatalog.factor(for: type))
        context.insert(new)
        return new
    }

    func save(in context: ModelContext) {
        guard phase == .review else { return }
        let tripID = UUID()
        for leg in legs {
            let target = Self.activity(for: leg.type, in: context)
            let event = ActivityEvent(quantity: leg.km, activity: target)
            event.createdAt = startedAt
            event.tripID = tripID
            event.duration = leg.seconds
            // The value shown during the trip is the value that gets saved.
            event.factor = EmissionCatalog.factor(for: leg.type)
            context.insert(event)
        }
        if hasVehicleLeg {
            UserDefaults.standard.set(vehicle.rawValue, forKey: vehicleKey)
            if let first = meter.first, let last = meter.last { memory.remember(vehicle, from: first, to: last) }
        }
        try? context.save()
        // Automatic trips are saved without Home on screen, so the widgets are updated here.
        WidgetBridge.refresh(activities: (try? context.fetch(FetchDescriptor<Activity>())) ?? [])
        reset()
    }

    func discard() {
        stopSensors()
        endLiveActivity()
        reset()
    }

    private func reset() {
        phase = .idle
        isAutomatic = false
        meter = TripMeter()
        UserDefaults.standard.removeObject(forKey: savedKey)
    }

    #if DEBUG
    /// Fills in a trip without sensors, for screenshots.
    func showDemo(_ phase: Phase) {
        guard self.phase == .idle else { return }
        startedAt = .now.addingTimeInterval(-26 * 60)
        meter = TripMeter()
        var fix = TripMeter.Fix(latitude: 45.46, longitude: 9.19, accuracy: 5, speed: 1.4, time: startedAt)
        meter.add(fix, detected: .walk)
        for step in 1...220 {
            let walking = step <= 40
            fix.latitude += walking ? 0.0002 : 0.0009
            fix.time += walking ? 16 : 5
            meter.add(fix, detected: walking ? .walk : .vehicle)
        }
        vehicle = .train
        self.phase = phase
    }
    #endif

    // MARK: Sensors

    private func startMotion() {
        guard CMMotionActivityManager.isActivityAvailable() else { return }
        motion.startActivityUpdates(to: .main) { [weak self] activity in
            guard let activity, activity.confidence != .low else { return }
            MainActor.assumeIsolated {
                if activity.automotive { self?.detected = .vehicle }
                else if activity.cycling { self?.detected = .bike }
                else if activity.walking || activity.running { self?.detected = .walk }
                // Stationary and unknown keep the previous mode: a stop at a light isn't a new leg.
            }
        }
    }

    private func stopSensors() {
        idleCheck?.cancel()
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        motion.stopActivityUpdates()
    }

    fileprivate func receive(_ locations: [CLLocation]) {
        if phase == .idle, let last = locations.last { checkForDrive(last) }
        guard phase == .tracking else { return }
        var moved = false
        for location in locations where location.timestamp >= startedAt.addingTimeInterval(-5) {
            let fix = TripMeter.Fix(
                latitude: location.coordinate.latitude, longitude: location.coordinate.longitude,
                accuracy: location.horizontalAccuracy, speed: location.speed, time: location.timestamp
            )
            if meter.add(fix, detected: detected) { moved = true }
        }
        if moved {
            lastMovement = .now
            if meter.mode == .vehicle { lastDriving = .now }
            pushLiveActivity(force: false)
        }
        endIfIdle()
    }

    private func endIfIdle() {
        guard phase == .tracking else { return }
        if isAutomatic {
            if Date.now.timeIntervalSince(lastDriving) > idleLimit { finishAutomatic() }
        } else if Date.now.timeIntervalSince(lastMovement) > idleLimit {
            stop()
            if phase == .review { notifyAutoStop() }
        }
    }

    /// Location updates can go quiet after parking, so the end is also checked once a minute.
    private func watchForIdle() {
        idleCheck?.cancel()
        idleCheck = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                guard !Task.isCancelled, let self, self.phase == .tracking else { return }
                self.endIfIdle()
            }
        }
    }

    fileprivate func authorizationChanged() {
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            if wantsStart { begin() }
            updateDriveDetection()
        case .denied, .restricted:
            if wantsStart { locationDenied = true; wantsStart = false }
            if phase == .tracking { stop() }
            updateDriveDetection()
        default:
            break
        }
    }

    private func notifyAutoStop() {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "trip.autostop.title")
        content.body = String(localized: "trip.autostop.body")
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "trip.autostop", content: content, trigger: nil))
    }

    // MARK: Live Activity

    private var liveState: TripActivityAttributes.ContentState {
        .init(
            distanceKm: distanceKm, emittedKg: emittedKg, avoidedKg: avoidedKg,
            modeSymbol: currentType.symbol, modeName: currentType.localizedDefaultName
        )
    }

    private func startLiveActivity() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attributes = TripActivityAttributes(
            startedAt: startedAt,
            title: String(localized: "trip.live.title"),
            emittedLabel: String(localized: "CO₂ emitted"),
            avoidedLabel: String(localized: "trip.avoided")
        )
        activity = try? ActivityKit.Activity.request(attributes: attributes, content: .init(state: liveState, staleDate: nil))
    }

    private func pushLiveActivity(force: Bool) {
        guard phase == .tracking, force || Date.now.timeIntervalSince(lastPush) > 5 else { return }
        lastPush = .now
        persist()
        guard let activity else { return }
        let content = ActivityContent(state: liveState, staleDate: Date.now.addingTimeInterval(15 * 60))
        Task { await activity.update(content) }
    }

    private func endLiveActivity() {
        var state = liveState
        state.isFinished = true
        let content = ActivityContent(state: state, staleDate: nil)
        activity = nil
        Task {
            for item in ActivityKit.Activity<TripActivityAttributes>.activities {
                await item.end(content, dismissalPolicy: .immediate)
            }
        }
    }

    // MARK: Persistence

    private func persist() {
        let saved = Saved(phase: phase, meter: meter, startedAt: startedAt, vehicle: vehicle.rawValue, isAutomatic: isAutomatic)
        UserDefaults.standard.set(try? JSONEncoder().encode(saved), forKey: savedKey)
    }

    /// If the app was closed mid-trip, keep what was recorded and ask the user to review it.
    private func restore() {
        guard let data = UserDefaults.standard.data(forKey: savedKey),
              let saved = try? JSONDecoder().decode(Saved.self, from: data) else { return }
        meter = saved.meter
        startedAt = saved.startedAt
        vehicle = ActivityEmissionType(rawValue: saved.vehicle) ?? .car
        endLiveActivity()
        if legs.isEmpty { reset(); return }
        phase = .review
        if saved.isAutomatic == true { finishAutomatic() } else { persist() }
    }
}

extension TripTracker: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        MainActor.assumeIsolated { receive(locations) }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated { authorizationChanged() }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Trip location error: \(error.localizedDescription)")
    }
}

extension ActivityEmissionType {
    var symbol: String {
        switch self {
        case .walking: return "figure.walk"
        case .biking: return "bicycle"
        case .car: return "car.fill"
        case .bus: return "bus.fill"
        case .train: return "tram.fill"
        case .motorcycle: return "motorcycle.fill"
        case .airplane: return "airplane"
        case .boat: return "ferry.fill"
        default: return "leaf.fill"
        }
    }
}
