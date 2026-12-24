//
//  WalkingRunningDistanceView.swift
//  trackCO2
//
//  Created by Giuseppe Cosenza on 15/07/25.
//

import SwiftUI

struct WalkingRunningDistanceView: View {
    @State private var healthKitManager = HealthKitManager.shared
    
    private var walkingCompensationPerKm: Double {
        -EmissionCatalog.factor(for: .walking)
    }
    
    private func compensatedCO2(distanceMeters: Double) -> Double {
        let km = distanceMeters / 1000.0
        return km * walkingCompensationPerKm // kg CO2
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            CardHeader(title: "Step Distance", opens: false)
            BigNumber(DistanceFormat.string(km: healthKitManager.todayDistance / 1000.0), size: 36)
            Text(String(format: String(localized: "amount.avoided"), TripFormat.kg(compensatedCO2(distanceMeters: healthKitManager.todayDistance))))
                .font(.caption)
                .foregroundStyle(.secondary)
            HourBars(data: healthKitManager.distancePerHour, color: .blue)
        }
        .homeCard()
    }
}

#Preview {
    WalkingRunningDistanceView()
}
