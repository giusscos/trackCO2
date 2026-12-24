//
//  EmiWidgets.swift
//  Widget extension: weekly CO₂ widget and the live trip on the Lock Screen
//

import ActivityKit
import SwiftUI
import WidgetKit

@main
struct EmiWidgets: WidgetBundle {
    var body: some Widget {
        EmiWeekWidget()
        TripLiveActivity()
    }
}

// MARK: - Weekly widget

struct WeekEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct WeekProvider: TimelineProvider {
    func placeholder(in context: Context) -> WeekEntry { WeekEntry(date: .now, snapshot: .sample()) }

    func getSnapshot(in context: Context, completion: @escaping (WeekEntry) -> Void) {
        completion(WeekEntry(date: .now, snapshot: context.isPreview ? WidgetSnapshot.load() ?? .sample() : current))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WeekEntry>) -> Void) {
        // The app reloads the widget when its data changes. In between, each midnight moves the week on by a day.
        let snapshot = current
        let today = Calendar.current.startOfDay(for: .now)
        let midnights = (1...7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: today) }
        completion(Timeline(entries: ([.now] + midnights).map { WeekEntry(date: $0, snapshot: snapshot) }, policy: .atEnd))
    }

    /// Never sample numbers on a real Home Screen: before the first entry the full budget is left.
    private var current: WidgetSnapshot {
        WidgetSnapshot.load() ?? WidgetSnapshot(budgetKg: 115, days: [], streak: 0, lastLogged: nil, step: nil)
    }
}

struct EmiWeekWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshot.kind, provider: WeekProvider()) { entry in
            WeekWidget(entry: entry)
                .containerBackground(Color(.systemBackground), for: .widget)
                .widgetURL(URL(string: "claud://log"))
        }
        .configurationDisplayName("widget.name")
        .description("widget.description")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryCircular, .accessoryRectangular, .accessoryInline,
        ])
    }
}

private struct WeekWidget: View {
    let entry: WeekEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        WeekWidgetView(family: family, week: WidgetWeek(entry.snapshot, on: entry.date))
    }
}

// MARK: - Live trip

struct TripLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TripActivityAttributes.self) { context in
            TripLockScreenView(attributes: context.attributes, state: context.state)
                .padding(16)
                .activityBackgroundTint(Color(.systemBackground).opacity(0.75))
                .widgetURL(URL(string: "claud://trips"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.state.modeName, systemImage: context.state.modeSymbol)
                        .font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(Fmt.km(context.state.distanceKm)).font(.headline.monospacedDigit())
                }
                DynamicIslandExpandedRegion(.bottom) {
                    TripAmounts(attributes: context.attributes, state: context.state)
                }
            } compactLeading: {
                Image(systemName: context.state.modeSymbol).foregroundStyle(.green)
            } compactTrailing: {
                Text(Fmt.kg(context.state.emittedKg)).font(.caption2.monospacedDigit().weight(.semibold))
            } minimal: {
                Image(systemName: context.state.modeSymbol).foregroundStyle(.green)
            }
            .widgetURL(URL(string: "claud://trips"))
        }
    }
}

private enum Fmt {
    static func km(_ v: Double) -> String { DistanceFormat.string(km: v) }
    static func kg(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(2))) + " kg" }
}

private struct TripLockScreenView: View {
    let attributes: TripActivityAttributes
    let state: TripActivityAttributes.ContentState

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Label(state.modeName, systemImage: state.modeSymbol).font(.headline)
                Spacer()
                if !state.isFinished {
                    Text(attributes.startedAt, style: .timer)
                        .font(.subheadline.monospacedDigit())
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: 80)
                }
                Text(Fmt.km(state.distanceKm)).font(.headline.monospacedDigit())
            }
            TripAmounts(attributes: attributes, state: state)
        }
    }
}

private struct TripAmounts: View {
    let attributes: TripActivityAttributes
    let state: TripActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 14) {
            MiniCloud(score: state.emittedKg > state.avoidedKg ? 0.4 : 0.9).frame(width: 46)
            amount(state.emittedKg, attributes.emittedLabel, .orange)
            Spacer()
            amount(state.avoidedKg, attributes.avoidedLabel, .green)
        }
    }

    private func amount(_ kg: Double, _ label: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(Fmt.kg(kg))
                .font(.system(.title3, design: .rounded, weight: .bold).monospacedDigit())
                .foregroundStyle(color)
                .contentTransition(.numericText())
            Text(label).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
    }
}
