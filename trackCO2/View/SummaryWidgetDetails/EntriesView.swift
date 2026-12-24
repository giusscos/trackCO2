//
//  EntriesView.swift
//  trackCO2
//

import Charts
import SwiftData
import SwiftUI

/// The three ways to draw the detail chart; people pick one from the menu. All use the thin capsules and faint grid of the step count card.
enum EntryChartStyle: String, CaseIterable, Identifiable {
    case timeline, groups, comparison
    static let storageKey = "entryChartStyle"
    static let standard = EntryChartStyle.groups
    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .timeline: return "chart.style.timeline"
        case .groups: return "chart.style.groups"
        case .comparison: return "chart.style.comparison"
        }
    }

    var symbol: String {
        switch self {
        case .timeline: return "chart.bar.fill"
        case .groups: return "chart.bar.xaxis"
        case .comparison: return "arrow.left.arrow.right"
        }
    }
}

/// A period and how it is cut into bars.
enum EntryRange: String, CaseIterable, Identifiable {
    case day, week, month, year, all
    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .day: return "Day"
        case .week: return "Week"
        case .month: return "Month"
        case .year: return "Year"
        case .all: return "All"
        }
    }

    var unit: Calendar.Component {
        switch self {
        case .day: return .hour
        case .week, .month: return .day
        case .year, .all: return .month
        }
    }

    var barWidth: CGFloat {
        switch self {
        case .day, .month: return 8
        case .week: return 24
        case .year, .all: return 16
        }
    }

    private var period: Calendar.Component {
        switch self {
        case .day: return .day
        case .week: return .weekOfYear
        case .month: return .month
        case .year, .all: return .year
        }
    }

    func interval(offset: Int, first: Date?, now: Date = .now, calendar: Calendar = .current) -> DateInterval {
        if self == .all {
            let end = calendar.dateInterval(of: .month, for: now)?.end ?? now
            let halfYear = calendar.date(byAdding: .month, value: -6, to: end) ?? now
            let start = calendar.dateInterval(of: .month, for: min(first ?? now, now))?.start ?? now
            return DateInterval(start: min(start, halfYear), end: end)
        }
        let day = calendar.date(byAdding: period, value: offset, to: now) ?? now
        return calendar.dateInterval(of: period, for: day) ?? DateInterval(start: now, duration: 86_400)
    }
}

/// Everything the page shows for one period, worked out in one pass.
struct EntrySummary {
    enum Kind { case emitted, avoided, all }

    struct Bar: Identifiable {
        let date: Date
        let group: ReportView.Group
        let kg: Double
        var id: String { "\(date.timeIntervalSince1970)\(group.rawValue)" }
    }

    struct Row: Identifiable {
        let id: UUID
        let emoji: String
        let name: String
        let color: Color
        var kg: Double
        var count: Int
    }

    let interval: DateInterval
    let previousInterval: DateInterval
    let events: [ActivityEvent]
    let bars: [Bar]
    /// Totals per bar, whatever the group.
    let totals: [Date: Double]
    /// The period before, moved onto this period's dates.
    let previousTotals: [Date: Double]
    let rows: [Row]
    let total: Double
    let avoided: Double
    /// The period before. While a period is still running, only up to the same point.
    let previous: Double?
    let isRunning: Bool

    init(kind: Kind, range: EntryRange, offset: Int, all: [ActivityEvent], now: Date = .now, calendar: Calendar = .current) {
        func kg(_ event: ActivityEvent) -> Double { kind == .avoided ? event.avoidedKg : event.emittedKg }
        func slot(_ date: Date) -> Date { calendar.dateInterval(of: range.unit, for: date)?.start ?? date }

        let interval = range.interval(offset: offset, first: all.map(\.createdAt).min(), now: now, calendar: calendar)
        let before = range == .all ? interval : range.interval(offset: offset - 1, first: nil, now: now, calendar: calendar)
        let running = interval.contains(now)
        let matching = all.filter { event in
            guard let type = event.activity?.type else { return false }
            switch kind {
            case .all: return true
            case .emitted: return !type.isCO2Reducing
            case .avoided: return type.isCO2Reducing
            }
        }
        let current = matching.filter { $0.createdAt >= interval.start && $0.createdAt < interval.end }

        var slots: [Date: [ReportView.Group: Double]] = [:]
        var found: [UUID: Row] = [:]
        for event in current {
            guard let activity = event.activity else { continue }
            let group = ReportView.Group.of(activity.type)
            slots[slot(event.createdAt), default: [:]][group, default: 0] += kg(event)
            found[activity.id, default: Row(id: activity.id, emoji: activity.type.emoji, name: activity.displayName, color: group.color, kg: 0, count: 0)].kg += kg(event)
            found[activity.id]?.count += 1
        }
        bars = slots.flatMap { date, groups in
            ReportView.Group.allCases.compactMap { group in groups[group].map { Bar(date: date, group: group, kg: $0) } }
        }.sorted { ($0.date, $0.group.rawValue) < ($1.date, $1.group.rawValue) }
        totals = slots.mapValues { $0.values.reduce(0, +) }
        rows = found.values.filter { $0.kg > 0 }.sorted { $0.kg > $1.kg }
        events = current
        total = current.reduce(0) { $0 + kg($1) }
        avoided = current.reduce(0) { $0 + $1.avoidedKg }
        self.interval = interval
        previousInterval = before
        isRunning = running

        guard range != .all else { previousTotals = [:]; previous = nil; return }
        let earlier = matching.filter { $0.createdAt >= before.start && $0.createdAt < before.end }
        var moved: [Date: Double] = [:]
        for event in earlier {
            let steps = calendar.dateComponents([range.unit], from: before.start, to: slot(event.createdAt)).value(for: range.unit) ?? 0
            guard let date = calendar.date(byAdding: range.unit, value: steps, to: interval.start), date < interval.end else { continue }
            moved[date, default: 0] += kg(event)
        }
        previousTotals = moved
        let cutoff = running ? before.start.addingTimeInterval(now.timeIntervalSince(interval.start)) : before.end
        previous = earlier.isEmpty ? nil : earlier.filter { $0.createdAt < cutoff }.reduce(0) { $0 + kg($1) }
    }

    /// Mean of the bars that have entries.
    var average: Double? {
        let filled = totals.values.filter { $0 > 0 }
        return filled.count > 1 ? filled.reduce(0, +) / Double(filled.count) : nil
    }
}

struct EntryChart: View {
    let summary: EntrySummary
    let range: EntryRange
    let style: EntryChartStyle
    let color: Color
    @Binding var selection: Date?

    private var selectedSlot: Date? {
        selection.flatMap { Calendar.current.dateInterval(of: range.unit, for: $0)?.start }
    }

    private func opacity(_ date: Date) -> Double { selectedSlot == nil || selectedSlot == date ? 1 : 0.35 }

    var body: some View {
        Chart {
            switch style {
            case .timeline:
                ForEach(summary.totals.sorted { $0.key < $1.key }, id: \.key) { date, kg in
                    bar(date, kg).foregroundStyle(color.opacity(opacity(date)))
                }
                if let average = summary.average {
                    RuleMark(y: .value("Average", average))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(.secondary)
                }
            case .groups:
                ForEach(summary.bars) { item in
                    BarMark(x: .value("Date", item.date, unit: range.unit), y: .value("kg", item.kg), width: .fixed(range.barWidth))
                        .clipShape(Capsule())
                        .foregroundStyle(item.group.color.opacity(opacity(item.date)))
                }
            case .comparison:
                ForEach(summary.previousTotals.sorted { $0.key < $1.key }, id: \.key) { date, kg in
                    BarMark(x: .value("Date", date, unit: range.unit), yStart: .value("kg", 0), yEnd: .value("kg", kg), width: .fixed(range.barWidth * 1.35))
                        .clipShape(Capsule())
                        .foregroundStyle(Color.secondary.opacity(0.25))
                }
                ForEach(summary.totals.sorted { $0.key < $1.key }, id: \.key) { date, kg in
                    BarMark(x: .value("Date", date, unit: range.unit), yStart: .value("kg", 0), yEnd: .value("kg", kg), width: .fixed(range.barWidth * 0.65))
                        .clipShape(Capsule())
                        .foregroundStyle(color.opacity(opacity(date)))
                }
            }
        }
        .chartXScale(domain: summary.interval.start...summary.interval.end)
        .chartXSelection(value: $selection)
        .chartXAxis {
            // The faint line per bar is what gives the Home cards their look.
            AxisMarks(values: .stride(by: range.unit)) { _ in
                AxisGridLine().foregroundStyle(Color.gray.opacity(0.25))
            }
            labels
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(Color.gray.opacity(0.25))
                AxisValueLabel {
                    if let kg = value.as(Double.self) {
                        Text(verbatim: kg.formatted(.number.precision(.fractionLength(0...1))) + " kg")
                    }
                }
            }
        }
        .frame(height: 200)
    }

    private func bar(_ date: Date, _ kg: Double) -> some ChartContent {
        BarMark(x: .value("Date", date, unit: range.unit), y: .value("kg", kg), width: .fixed(range.barWidth))
            .clipShape(Capsule())
    }

    @AxisContentBuilder private var labels: some AxisContent {
        switch range {
        case .day:
            AxisMarks(values: .stride(by: .hour, count: 6)) { _ in AxisTick(); AxisValueLabel(format: .dateTime.hour()) }
        case .week:
            AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true) }
        case .month:
            AxisMarks(values: .stride(by: .day, count: 7)) { _ in AxisTick(); AxisValueLabel(format: .dateTime.day()) }
        case .year:
            AxisMarks(values: .stride(by: .month)) { _ in AxisValueLabel(format: .dateTime.month(.narrow), centered: true) }
        case .all:
            AxisMarks(values: .automatic(desiredCount: 5)) { _ in AxisTick(); AxisValueLabel(format: .dateTime.month(.abbreviated)) }
        }
    }
}

/// Detail page behind the CO₂ cards on Home: one chart, what it is made of, and the entries.
struct EntriesView: View {
    let kind: EntrySummary.Kind

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ActivityEvent.createdAt, order: .reverse) private var allEvents: [ActivityEvent]
    @AppStorage(EntryChartStyle.storageKey) private var style = EntryChartStyle.standard
    @State private var range: EntryRange = .week
    @State private var offset = 0
    @State private var selection: Date?

    private var color: Color { kind == .avoided ? .green : .blue }

    var body: some View {
        let summary = EntrySummary(kind: kind, range: range, offset: offset, all: allEvents)
        List {
            Section {
                Picker("Range", selection: $range.animation()) {
                    ForEach(EntryRange.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)

                header(summary)
                if summary.total > 0 {
                    EntryChart(summary: summary, range: range, style: style, color: color, selection: $selection)
                    legend(summary)
                } else {
                    Text("No data for this range.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 200)
                }
            }
            .listRowSeparator(.hidden)

            if summary.rows.count > 1 {
                Section("chart.byActivity") {
                    ForEach(summary.rows) { row in
                        ShareRow(row: row, total: summary.total)
                    }
                }
            }

            Section {
                ForEach(summary.events) { event in
                    NavigationLink { EntryDetailView(event: event) } label: { EntryRow(event: event) }
                }
                .onDelete { indexes in
                    for index in indexes { modelContext.delete(summary.events[index]) }
                }
            }
        }
        .navigationTitle(title)
        .toolbar {
            Menu {
                Picker("chart.style", selection: $style.animation()) {
                    ForEach(EntryChartStyle.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                }
                .pickerStyle(.inline)
            } label: {
                Label("chart.style", systemImage: style.symbol)
            }
        }
        .onChange(of: range) { _, _ in offset = 0; selection = nil }
        .onChange(of: offset) { _, _ in selection = nil }
        .sensoryFeedback(.selection, trigger: selection.flatMap { Calendar.current.dateInterval(of: range.unit, for: $0)?.start })
    }

    private var title: LocalizedStringKey {
        switch kind {
        case .emitted: return "Consumption Events"
        case .avoided: return "Compensation Events"
        case .all: return "All Events"
        }
    }

    @ViewBuilder private func header(_ summary: EntrySummary) -> some View {
        let slot = selection.flatMap { Calendar.current.dateInterval(of: range.unit, for: $0)?.start }
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: slot.map(slotLabel) ?? periodLabel(summary.interval))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(verbatim: TripFormat.kg(slot.map { summary.totals[$0] ?? 0 } ?? summary.total))
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
                // Hidden, not removed, while a bar is touched, so the chart stays in place.
                if let previous = summary.previous {
                    Text(verbatim: String(format: summary.isRunning ? String(localized: "chart.previousNow") : String(localized: "chart.previous"), TripFormat.kg(previous)))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .opacity(slot == nil ? 1 : 0)
                }
                if kind == .all, summary.avoided > 0 {
                    Text(verbatim: String(format: String(localized: "amount.avoided"), TripFormat.kg(summary.avoided)))
                        .font(.caption)
                        .foregroundStyle(.green)
                        .opacity(slot == nil ? 1 : 0)
                }
            }
            Spacer()
            if range != .all {
                HStack(spacing: 20) {
                    Button("chart.earlier", systemImage: "chevron.left") { withAnimation { offset -= 1 } }
                    Button("chart.later", systemImage: "chevron.right") { withAnimation { offset += 1 } }
                        .disabled(offset >= 0)
                }
                .labelStyle(.iconOnly)
                .font(.emi(.headline, .bold))
                .buttonStyle(.borderless)
                .padding(.top, 8)
            }
        }
    }

    @ViewBuilder private func legend(_ summary: EntrySummary) -> some View {
        switch style {
        case .timeline:
            if let average = summary.average {
                LegendItem(color: .secondary, text: String(format: String(localized: "chart.average"), TripFormat.kg(average)))
            }
        case .groups:
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { groupLegend(summary) }
                VStack(alignment: .leading) { groupLegend(summary) }
            }
        case .comparison:
            HStack(spacing: 16) {
                LegendItem(color: color, text: periodLabel(summary.interval))
                if range != .all { LegendItem(color: .secondary.opacity(0.4), text: periodLabel(summary.previousInterval)) }
            }
        }
    }

    private func groupLegend(_ summary: EntrySummary) -> some View {
        ForEach(ReportView.Group.allCases.filter { group in summary.bars.contains { $0.group == group } }) {
            LegendItem(color: $0.color, text: $0.title)
        }
    }

    private func slotLabel(_ date: Date) -> String {
        switch range.unit {
        case .hour: return date.formatted(.dateTime.weekday().day().month().hour())
        case .day: return date.formatted(.dateTime.weekday(.wide).day().month())
        default: return date.formatted(.dateTime.month(.wide).year())
        }
    }

    private func periodLabel(_ interval: DateInterval) -> String {
        switch range {
        case .day: return interval.start.formatted(.dateTime.weekday().day().month())
        case .month: return interval.start.formatted(.dateTime.month(.wide).year())
        case .year: return interval.start.formatted(.dateTime.year())
        case .week, .all:
            let last = interval.end.addingTimeInterval(-1)
            return (interval.start..<last).formatted(.interval.day().month(.abbreviated))
        }
    }
}

private struct LegendItem: View {
    let color: Color
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Capsule().fill(color).frame(width: 7, height: 16)
            Text(verbatim: text).font(.caption).foregroundStyle(.secondary)
        }
    }
}

private struct ShareRow: View {
    let row: EntrySummary.Row
    let total: Double

    var body: some View {
        let share = total > 0 ? row.kg / total : 0
        HStack(spacing: 12) {
        RoundIcon(emoji: row.emoji)
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(verbatim: row.name).font(.subheadline.weight(.semibold))
                Spacer()
                Text(verbatim: TripFormat.kg(row.kg)).font(.emi(.headline))
            }
            HStack {
                ThickBar(progress: share, color: row.color, height: 8)
                Text(verbatim: share.formatted(.percent.precision(.fractionLength(0))))
                    .font(.caption).foregroundStyle(.secondary)
                    .frame(minWidth: 36, alignment: .trailing)
            }
        }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct EntryRow: View {
    let event: ActivityEvent

    var body: some View {
        if let activity = event.activity {
            HStack {
                RoundIcon(emoji: activity.type.emoji)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: activity.displayName).font(.subheadline.weight(.semibold))
                    Text(event.createdAt, format: .dateTime.day().month(.abbreviated).year())
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(verbatim: TripFormat.kg(abs(event.signedKg)))
                    .font(.emi(.headline))
                    .foregroundStyle(event.signedKg < 0 ? .green : .primary)
            }
        } else {
            Text("Unknown Activity")
        }
    }
}

#Preview {
    NavigationStack { EntriesView(kind: .all) }
}
