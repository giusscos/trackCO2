//
//  ActivityEvent.swift
//  trackCO2
//
//  Created by Giuseppe Cosenza on 01/07/25.
//

import Foundation
import SwiftData

@Model
class ActivityEvent {
    var id: UUID = UUID()
    var quantity: Double = 0.0
    var createdAt: Date = Date()
    /// CO₂ value at the time of logging, so later edits to the activity don't rewrite history.
    var factor: Double?
    /// Shared by the legs of one live-tracked trip.
    var tripID: UUID?
    /// Seconds in motion, for live-tracked trips.
    var duration: Double?

    @Relationship var activity: Activity?

    init(quantity: Double, activity: Activity?) {
        self.quantity = quantity
        self.activity = activity
        self.factor = activity?.co2Emission
    }

    /// Positive when emitted, negative when avoided.
    var signedKg: Double { quantity * (factor ?? activity?.co2Emission ?? 0) }
    var emittedKg: Double { max(0, signedKg) }
    var avoidedKg: Double { max(0, -signedKg) }
}
