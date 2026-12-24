//
//  CompensationView.swift
//  trackCO2
//
//  Created by Giuseppe Cosenza on 02/07/25.
//

import SwiftData
import SwiftUI

struct CompensationView: View {
    @Query var activities: [Activity] = []
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            NavigationLink {
                EntriesView(kind: .avoided)
            } label: {
                CardHeader(title: "Compensation")
            }
            .buttonStyle(.plain)
            HStack(spacing: 8) {
                BigNumber(BigNumber.kg(calculateCO2Totals(activities: activities).compensation), unit: "kg", size: 36)
                Spacer(minLength: 0)
                Image(systemName: "leaf.fill").font(.title2).foregroundStyle(.green)
            }
        }
        .homeCard()
    }
}

#Preview {
    CompensationView()
}
