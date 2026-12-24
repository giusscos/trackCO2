//
//  ConsumptionView.swift
//  trackCO2
//
//  Created by Giuseppe Cosenza on 02/07/25.
//

import SwiftData
import SwiftUI

struct ConsumptionView: View {
    @Query var activities: [Activity] = []
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            NavigationLink {
                EntriesView(kind: .emitted)
            } label: {
                CardHeader(title: "Consumption")
            }
            .buttonStyle(.plain)
            HStack(spacing: 8) {
                BigNumber(BigNumber.kg(calculateCO2Totals(activities: activities).consumption), unit: "kg", size: 36)
                Spacer(minLength: 0)
                Image(systemName: "smoke.fill").font(.title2).foregroundStyle(.orange)
            }
        }
        .homeCard()
    }
}

#Preview {
    ConsumptionView()
}
