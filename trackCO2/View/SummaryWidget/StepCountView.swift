//
//  StepCountView.swift
//  trackCO2
//
//  Created by Giuseppe Cosenza on 15/07/25.
//

import SwiftUI

struct StepCountView: View {
    @State private var healthKitManager = HealthKitManager.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            CardHeader(title: "Step Count", opens: false)
            BigNumber(Int(healthKitManager.todaySteps).formatted(), size: 36)
            HourBars(data: healthKitManager.stepsPerHour, color: .green)
        }
        .homeCard()
    }
}

/// The day in two-hour capsules.
struct HourBars: View {
    let data: [Double]
    let color: Color

    var body: some View {
        let bars = stride(from: 0, to: data.count, by: 2).map { data[$0..<min($0 + 2, data.count)].reduce(0, +) }
        let top = max(bars.max() ?? 0, 0.001)
        VStack(spacing: 4) {
            HStack(spacing: 0) {
                ForEach(bars.indices, id: \.self) { index in
                    GeometryReader { geo in
                        Capsule().fill(.primary.opacity(0.07))
                            .overlay(alignment: .bottom) {
                                if bars[index] > 0 {
                                    Capsule().fill(color).frame(height: max(geo.size.width, geo.size.height * bars[index] / top))
                                }
                            }
                    }
                    .frame(width: 7)
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 56)
            HStack {
                ForEach(["00", "06", "12", "18", "24"], id: \.self) { hour in
                    Text(verbatim: hour)
                    if hour != "24" { Spacer(minLength: 0) }
                }
            }
            .font(.caption2.weight(.medium))
            .foregroundStyle(.secondary)
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

#Preview {
    StepCountView()
}
