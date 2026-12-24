//
//  ActivityEventTabView.swift
//  trackCO2
//
//  Created by Giuseppe Cosenza on 01/07/25.
//

import SwiftUI

/// One activity in the log screen: what this entry comes to, large, and the value it is based on.
struct ActivityEventTabView: View {
    @Environment(\.verticalSizeClass) var verticalSizeClass

    var activity: Activity
    var currentCO2Emission: Double = 0

    private var isHorizontal: Bool { verticalSizeClass == .compact }

    var body: some View {
        VStack(alignment: .leading, spacing: isHorizontal ? 4 : 12) {
            HStack(spacing: 12) {
                RoundIcon(emoji: activity.type.emoji)
                Text(activity.displayName)
                    .font(.emi(.title2))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            }

            VStack(alignment: .leading, spacing: 0) {
                BigNumber(
                    abs(currentCO2Emission).formatted(.number.precision(.fractionLength(2))), unit: "kg",
                    size: isHorizontal ? 40 : 60,
                    color: currentCO2Emission > 0 ? .orange : currentCO2Emission < 0 ? .green : .primary
                )
                Text(activity.type.isCO2Reducing ? "trip.avoided" : "CO₂ emitted")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 4) {
                Text("Reference")
                Spacer(minLength: 8)
                Text(verbatim: "\(abs(activity.co2Emission).formatted(.number.precision(.fractionLength(2)))) \(activity.emissionUnit.rawValue)/\(activity.quantityUnit.rawValue)")
                    .fontWeight(.bold)
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .homeCard(padding: 20)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 480)
        .padding(.horizontal)
    }
}

#Preview {
    ActivityEventTabView(
        activity: Activity(name: "Car", co2Emission: 0.15)
    )
}
