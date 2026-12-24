//
//  TrendsView.swift
//  trackCO2
//
//  Created by Giuseppe Cosenza on 05/07/25.
//

import SwiftUI
import SwiftData

struct TrendsView: View {
    @Query var activities: [Activity] = []
    
    var body: some View {
        let trends = ActivityTrend.all(activities: activities).prefix(3)
        VStack (alignment: .leading) {
            NavigationLink {
                PremiumGate(feature: .trends) {
                    ListTrendsView()
                }
            } label: {
                CardHeader(title: "Trends")
            }
            .buttonStyle(.plain)
            
            if trends.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("No activity data yet")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    
                    Text("Start logging activities to see your weekly trends")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(trends) { trend in
                        TrendRow(trend: trend)
                        if trend.id != trends.last?.id { Divider() }
                    }
                }
                .padding(.top, 4)
            }
        }
        .homeCard()
    }
}

#Preview {
    TrendsView()
}
