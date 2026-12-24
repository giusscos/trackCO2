//
//  WhatsNewView.swift
//  trackCO2
//

import FoundationModels
import SwiftUI

struct WhatsNewView: View {
    @Environment(\.dismiss) private var dismiss

    private struct Feature: Identifiable {
        var id: String { icon }
        let icon: String
        let accent: Color
        let text: LocalizedStringKey
    }

    /// Only mentions Apple Intelligence where it can really be used.
    private var features: [Feature] {
        allFeatures.filter { $0.icon != "sparkles" || Self.canWriteTips }
    }

    private static var canWriteTips: Bool {
        guard #available(iOS 26.0, *) else { return false }
        return SystemLanguageModel.default.isAvailable && SystemLanguageModel.default.supportsLocale()
    }

    private let allFeatures: [Feature] = [
        Feature(icon: "location.fill", accent: .green, text: "whats_new.v11.tracker"),
        Feature(icon: "car.fill", accent: .teal, text: "whats_new.v11.auto"),
        Feature(icon: "globe.europe.africa.fill", accent: .blue, text: "whats_new.v11.data"),
        Feature(icon: "graduationcap.fill", accent: .orange, text: "whats_new.v11.learn"),
        Feature(icon: "sparkles", accent: .pink, text: "whats_new.v11.tips"),
        Feature(icon: "cloud.fill", accent: .purple, text: "whats_new.v11.name")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("whats_new.title")
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                    .padding(.top, 40)
                    .padding(.bottom, 8)
                    .accessibilityAddTraits(.isHeader)

                ForEach(features) { feature in
                    HStack(spacing: 16) {
                        RoundIcon(symbol: feature.icon, color: feature.accent)
                        Text(feature.text)
                            .font(.body.weight(.medium))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
        }
        // Same pinned button as the paywall.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CapsuleButton("whats_new.cta") { dismiss() }
                .padding(.horizontal, 20)
                .padding(.top, 28)
                .padding(.bottom, 8)
                .background(
                    LinearGradient(
                        colors: [Color(.systemBackground).opacity(0), Color(.systemBackground)],
                        startPoint: .top,
                        endPoint: .center
                    )
                    .ignoresSafeArea()
                )
        }
    }
}

struct CapsuleButton: View {
    let title: LocalizedStringKey
    let action: () -> Void

    init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.emi(.headline, .bold))
                .foregroundStyle(Color(.systemBackground))
                .frame(maxWidth: .infinity, minHeight: 58)
                .background(Color.accentColor, in: Capsule())
        }
    }
}

/// Follows What's New: a link to the App Store review page, and an easy way out.
struct ReviewInviteView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var answered = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ClaudCloudView(color: ClaudHealth(score: 0.95).cloudBodyColor, baseEyeOpenness: 1, isHungry: false)
                    .padding(.top, 28)
                Text("review.title")
                    .font(.emi(.title))
                Text("review.body")
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 28)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 14) {
                CapsuleButton("review.cta") {
                    answered = true
                    AppReviewManager.markReviewRequested()
                    openURL(AppReviewManager.writeReviewURL)
                    dismiss()
                }
                Button("Not now") { dismiss() }
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onDisappear { if !answered { AppReviewManager.snooze() } }
    }
}

#Preview {
    WhatsNewView()
}
