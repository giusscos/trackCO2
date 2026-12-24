//
//  MostUsedView.swift
//  trackCO2
//
//  Created by Giuseppe Cosenza on 02/07/25.
//

import SwiftData
import SwiftUI

struct MostUsedView: View {
    @Query var activities: [Activity]
    
    var mostUsed: Activity? {
        findMostUsedActivity(activities: activities)
    }
    
    var body: some View {
        if let mostUsed = mostUsed {
            VStack(alignment: .leading, spacing: 6) {
                NavigationLink {
                    ListMostUsedView()
                } label: {
                    CardHeader(title: "Most used")
                }
                .buttonStyle(.plain)
                Text(mostUsed.type.emoji).font(.system(size: 36))
                Text(mostUsed.displayName)
                    .font(.emi(.title3))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            }
            .homeCard()
        }
    }
}

#Preview {
    MostUsedView()
}
