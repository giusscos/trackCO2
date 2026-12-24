//
//  StreakView.swift
//  trackCO2
//

import SwiftData
import SwiftUI

struct StreakView: View {
    @Query var activities: [Activity]

    var streak: Int { calculateCurrentStreak(activities: activities) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            CardHeader(title: "Streak", opens: false)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                BigNumber("\(streak)", color: streak == 0 ? .secondary : .primary)
                Text(streak == 1 ? "streak.day" : "days").font(.subheadline.weight(.bold))
                Spacer(minLength: 0)
                Text(streakEmoji).font(.title2)
            }
            Text(streakMessage)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .homeCard()
    }

    private var streakEmoji: String {
        switch streak {
        case 0: return "💤"
        case 1...2: return "🌱"
        case 3...6: return "🔥"
        case 7...13: return "🌍"
        default: return "🏆"
        }
    }

    private var streakMessage: LocalizedStringKey {
        switch streak {
        case 0: return "Log today to start a streak!"
        case 1: return "Good start — keep it going!"
        case 2...6: return "Building momentum!"
        case 7...13: return "One full week — amazing!"
        default: return "Incredible consistency!"
        }
    }
}

#Preview {
    StreakView()
}
