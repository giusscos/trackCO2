//
//  ShareCardView.swift
//  trackCO2
//

import SwiftUI

/// Rendered off-screen by ImageRenderer to produce the share image.
struct ShareCardView: View {
    let activities: [Activity]

    private var totals: (consumption: Double, compensation: Double) {
        calculateCO2Totals(activities: activities)
    }
    private var streak: Int { calculateCurrentStreak(activities: activities) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("My CO₂ Footprint")
                        .font(.emi(.title2))
                    Text(Date().formatted(.dateTime.month(.wide).year()))
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Text("🌍")
                    .font(.system(size: 52))
            }

            // Stats row
            HStack(spacing: 12) {
                ShareStatCard(title: "Emitted", value: totals.consumption, suffix: "kg", color: .orange)
                ShareStatCard(title: "trip.avoided", value: totals.compensation, suffix: "kg", color: .green)
            }

            // Streak
            if streak > 0 {
                HStack(spacing: 8) {
                    Text("🔥")
                    Text("\(streak)-day logging streak")
                        .font(.emi(.subheadline, .bold))
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(Color.orange.opacity(0.12), in: Capsule())
            }

            // Footer
            Text("share.footer")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(width: 360)
        .background(Color(UIColor.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .shadow(color: .black.opacity(0.08), radius: 16, y: 4)
    }
}

private struct ShareStatCard: View {
    let title: LocalizedStringKey
    let value: Double
    let suffix: String
    let color: Color
    var prefix: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(prefix + BigNumber.kg(value))
                    .font(.system(size: 34, weight: .heavy, design: .rounded)).foregroundStyle(color)
                    .lineLimit(1).minimumScaleFactor(0.5)
                Text(suffix)
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// UIViewControllerRepresentable wrapper so we can present UIActivityViewController from SwiftUI.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
