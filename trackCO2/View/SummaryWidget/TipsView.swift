//
//  TipsView.swift
//  trackCO2
//
//  Created by Giuseppe Cosenza on 02/07/25.
//

import SwiftData
import SwiftUI

struct TipsView: View {
    @Query var activities: [Activity]

    private var tips: [GeneratedTip] {
        TipGenerator.generate(from: activities)
    }

    private var topTip: GeneratedTip? {
        tips.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            NavigationLink {
                PremiumGate(feature: .tips) {
                    ListTipsView()
                }
            } label: {
                CardHeader(title: "Tips")
            }
            .buttonStyle(.plain)

            if let tip = topTip {
                Text(tip.message)
                    .font(.emi(.headline))
                    .lineLimit(6)
                    .minimumScaleFactor(0.85)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .homeCard()
    }
}

#Preview {
    TipsView()
}
