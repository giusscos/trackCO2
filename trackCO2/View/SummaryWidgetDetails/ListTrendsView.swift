//
//  ListTrendsView.swift
//  trackCO2
//
//  Created by Giuseppe Cosenza on 05/07/25.
//

import Charts
import FoundationModels
import SwiftData
import SwiftUI

struct ListTrendsView: View {
    @Query private var activities: [Activity]

    var body: some View {
        let trends = ActivityTrend.all(activities: activities)
        List {
            if trends.isEmpty {
                ContentUnavailableView(
                    "No Activity Data",
                    systemImage: "chart.line.uptrend.xyaxis",
                    description: Text("You need at least 5 days of activity data to see trends")
                )
            } else {
                if #available(iOS 26.0, *) {
                    TrendIdeasSection(trends: ActivityTrend.worthATip(trends))
                }
                section(trends.filter { !$0.activity.type.isCO2Reducing }, title: "CO₂ emitted", footer: "trends.note")
                section(trends.filter { $0.activity.type.isCO2Reducing }, title: "Compensation Events", footer: nil)
            }
        }
        .navigationTitle("Trends")
    }

    @ViewBuilder
    private func section(_ trends: [ActivityTrend], title: LocalizedStringKey, footer: LocalizedStringKey?) -> some View {
        if !trends.isEmpty {
            Section {
                ForEach(trends) { TrendRow(trend: $0) }
            } header: {
                Text(title)
            } footer: {
                if let footer { Text(footer) }
            }
        }
    }
}

struct TrendRow: View {
    let trend: ActivityTrend

    private var avoids: Bool { trend.activity.type.isCO2Reducing }

    var body: some View {
        HStack(spacing: 12) {
            RoundIcon(emoji: trend.activity.type.emoji)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: trend.activity.displayName).font(.subheadline.weight(.semibold))
                Text(verbatim: TripFormat.kg(trend.current)).font(.emi(.title3))
                Text(verbatim: trend.change.text)
                    .font(.caption)
                    .foregroundStyle(changeColor)
            }
            Spacer(minLength: 8)
            TrendMiniChart(weeks: trend.weeks, color: avoids ? .green : .blue)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private var changeColor: Color {
        switch trend.change {
        case .new, .same: return .secondary
        case .more: return avoids ? .green : .orange
        case .less: return avoids ? .secondary : .green
        }
    }
}

extension ActivityTrend.Change {
    var text: String {
        switch self {
        case .new: return String(localized: "trends.new")
        case .same: return String(localized: "trends.usual")
        case .more(let kg): return String(format: String(localized: "trends.more"), TripFormat.kg(kg))
        case .less(let kg): return String(format: String(localized: "trends.less"), TripFormat.kg(kg))
        }
    }
}

/// Eight weeks in the same thin capsules as the step count card. This week is the solid one.
private struct TrendMiniChart: View {
    let weeks: [Double]
    let color: Color

    var body: some View {
        Chart(Array(weeks.enumerated()), id: \.offset) { index, kg in
            BarMark(x: .value("Week", index), y: .value("kg", kg), width: 7)
                .clipShape(Capsule())
                .foregroundStyle(color.opacity(index == weeks.count - 1 ? 1 : 0.4))
        }
        .chartXScale(domain: -0.5...7.5)
        .chartXAxis {
            AxisMarks(values: Array(0...7)) { _ in AxisGridLine().foregroundStyle(Color.gray.opacity(0.25)) }
        }
        .chartYAxis(.hidden)
        .frame(width: 96, height: 44)
        .accessibilityHidden(true)
    }
}

/// Ideas for what went up, written by Apple Intelligence. The app states the change itself.
@available(iOS 26.0, *)
private struct TrendIdeasSection: View {
    let trends: [ActivityTrend]

    private struct Cached: Codable { let key: String; let ideas: [String: [String]] }
    @AppStorage("trendIdeas") private var stored = Data()
    @State private var isWriting = false
    @State private var failed = false

    private var key: String {
        ([Date.now.formatted(.iso8601.year().month().day()), Locale.current.identifier] + trends.map(\.activity.type.rawValue)).joined(separator: "|")
    }

    var body: some View {
        let model = SystemLanguageModel.default
        if !trends.isEmpty, model.isAvailable, model.supportsLocale() {
            let cached = try? JSONDecoder().decode(Cached.self, from: stored)
            let ideas = cached?.key == key ? cached?.ideas ?? [:] : [:]
            Section {
                ForEach(trends) { trend in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(verbatim: "\(trend.activity.type.emoji) \(trend.activity.displayName)").font(.emi(.headline, .bold))
                        Text(verbatim: trend.change.text).font(.subheadline).foregroundStyle(.orange)
                        ForEach(ideas[trend.activity.type.rawValue] ?? [], id: \.self) { idea in
                            Label { Text(verbatim: idea) } icon: { Image(systemName: "checkmark").foregroundStyle(.green) }
                                .font(.subheadline)
                        }
                    }
                    .padding(.vertical, 4)
                }
                if isWriting {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("ai.writing").foregroundStyle(.secondary)
                    }
                } else if failed {
                    Text("ai.failed").font(.subheadline).foregroundStyle(.secondary)
                }
            } header: {
                Label("trends.ideas", systemImage: "sparkles")
            } footer: {
                Text("trends.ai.note")
            }
            .task(id: key) {
                guard ideas.isEmpty else { return }
                isWriting = true
                failed = false
                defer { isWriting = false }
                var written: [String: [String]] = [:]
                do {
                    for trend in trends {
                        let type = trend.activity.type
                        guard written[type.rawValue] == nil, let goal = TrendIdeas.goal(for: type) else { continue }
                        written[type.rawValue] = try await PersonalTipWriter.actions(goal: goal.goal, ideas: goal.ideas)
                    }
                } catch is CancellationError {
                    return
                } catch {}
                written = written.filter { !$0.value.isEmpty }
                failed = written.isEmpty
                if !written.isEmpty { stored = (try? JSONEncoder().encode(Cached(key: key, ideas: written))) ?? Data() }
            }
        }
    }
}

#Preview {
    NavigationStack { ListTrendsView() }
}
