//
//  ActivityRowView.swift
//  trackCO2
//
//  Created by Giuseppe Cosenza on 01/07/25.
//

import SwiftUI

struct ActivityRowView: View {
    var activity: Activity
    
    var body: some View {
        VStack (alignment: .leading) {
            HStack(spacing: 12) {
                RoundIcon(emoji: activity.type.emoji)
                
                VStack (alignment: .leading) {
                    Text(activity.displayName)
                        .font(.emi(.title3))
                    
                    if activity.activityDescription != "" {
                        Text(activity.activityDescription)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    
                    Text("\(activity.co2Emission, specifier: "%.2f") \(activity.emissionUnit.rawValue)/\(activity.quantityUnit.rawValue)")
                        .font(.emi(.headline, .bold))
                        .foregroundStyle(activity.type.isCO2Reducing ? .green : activity.co2Emission > 0 ? .orange : .blue)
                }
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    ActivityRowView(
        activity: Activity(name: "Car")
    )
}
