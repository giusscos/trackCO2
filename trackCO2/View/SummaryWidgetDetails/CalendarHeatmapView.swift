//
//  CalendarHeatmapView.swift
//  trackCO2
//

import SwiftData
import SwiftUI

struct CalendarHeatmapView: View {
    @Query var activities: [Activity]
    @State private var monthOffset: Int = 0

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    private var displayMonth: Date {
        calendar.date(byAdding: .month, value: monthOffset, to: Date()) ?? Date()
    }

    private var monthTitle: String {
        displayMonth.formatted(.dateTime.month(.wide).year())
    }

    private var daysInMonth: [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: displayMonth),
              let range = calendar.range(of: .day, in: .month, for: displayMonth) else { return [] }
        let start = interval.start
        let weekday = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        var days: [Date?] = Array(repeating: nil, count: weekday)
        for i in 0..<range.count {
            days.append(calendar.date(byAdding: .day, value: i, to: start))
        }
        return days
    }

    private var weekdayHeaders: [String] {
        let symbols = calendar.shortWeekdaySymbols
        let firstIndex = calendar.firstWeekday - 1
        return (symbols[firstIndex...] + symbols[..<firstIndex]).map { String($0.prefix(2)) }
    }

    var body: some View {
        let days = dailyEmissions(activities: activities)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 16) {
                    // Month navigation
                    HStack {
                        Button {
                            withAnimation(.spring(duration: 0.3)) { monthOffset -= 1 }
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.title3)
                        }

                        Text(monthTitle)
                            .font(.emi(.title2))
                            .frame(maxWidth: .infinity)

                        Button {
                            withAnimation(.spring(duration: 0.3)) { monthOffset = min(monthOffset + 1, 0) }
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.title3)
                        }
                        .disabled(monthOffset == 0)
                    }

                    // Weekday headers
                    HStack(spacing: 4) {
                        ForEach(weekdayHeaders, id: \.self) { symbol in
                            Text(symbol)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity)
                        }
                    }

                    // Day grid
                    LazyVGrid(columns: columns, spacing: 4) {
                        ForEach(Array(daysInMonth.enumerated()), id: \.offset) { _, date in
                            if let date {
                                DayCell(
                                    date: date,
                                    emitted: days[Calendar.current.startOfDay(for: date)]
                                )
                            } else {
                                Color.clear.aspectRatio(1, contentMode: .fill)
                            }
                        }
                    }

                    // Legend
                    HStack(spacing: 6) {
                        Text("Better")
                            .font(.caption2).foregroundStyle(.secondary)
                        ForEach(CO2DayStyle.legendSamples, id: \.self) { v in
                            let style = CO2DayStyle.style(for: v)
                            ZStack {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(style.color)
                                if let glyph = style.glyph {
                                    Text(glyph)
                                        .font(.system(size: 8))
                                }
                            }
                            .frame(width: 18, height: 18)
                            .accessibilityLabel(style.accessibilityLabel)
                        }
                        Text("Worse")
                            .font(.caption2).foregroundStyle(.secondary)
                        Spacer()
                        RoundedRectangle(cornerRadius: 3)
                            .fill(CO2DayStyle.style(for: nil).color)
                            .frame(width: 18, height: 18)
                        Text("No data")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .homeCard()

                // Monthly summary
                monthSummary(days)
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Activity Calendar")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func monthSummary(_ days: [Date: Double]) -> some View {
        let allDays = daysInMonth.compactMap { $0 }
        let values = allDays.compactMap { days[Calendar.current.startOfDay(for: $0)] }
        let total = values.reduce(0, +)
        let loggedDays = values.count
        let isWithinBudget = total <= Double(loggedDays) * CO2DayStyle.dailyBudget

        return VStack(alignment: .leading, spacing: 12) {
            Label("Monthly Summary", systemImage: isWithinBudget ? "leaf.fill" : "cloud.fill")
                .font(.emi(.headline, .bold))
                .foregroundStyle(isWithinBudget ? .green : .orange)

            HStack(spacing: 12) {
                SummaryTile(title: "Days logged", value: "\(loggedDays)", color: .blue)
                SummaryTile(
                    title: "Emitted",
                    value: BigNumber.kg(total) + " kg",
                    color: isWithinBudget ? .green : .red
                )
                SummaryTile(
                    title: "Avg/day",
                    value: loggedDays > 0 ? BigNumber.kg(total / Double(loggedDays)) + " kg" : "—",
                    color: .primary
                )
            }
        }
        .homeCard()
    }
}

private struct DayCell: View {
    let date: Date
    let emitted: Double?

    private let calendar = Calendar.current

    var body: some View {
        let isToday = calendar.isDateInToday(date)
        let isFuture = date > Date()
        let style = CO2DayStyle.style(for: isFuture ? nil : emitted)

        ZStack {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(isFuture ? Color.secondary.opacity(0.05) : style.color)

            VStack(spacing: 1) {
                Text("\(calendar.component(.day, from: date))")
                    .font(.emi(.caption, isToday ? .heavy : .semibold))
                    .foregroundStyle(isFuture ? Color.secondary.opacity(0.4) : .primary)

                if !isFuture, let glyph = style.glyph, emitted != nil {
                    Text(glyph)
                        .font(.system(size: 9))
                }
            }
        }
        .aspectRatio(1, contentMode: .fill)
        .overlay {
            if isToday {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Color.primary, lineWidth: 2.5)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(dayAccessibilityLabel(isToday: isToday, isFuture: isFuture, style: style))
    }

    private func dayAccessibilityLabel(isToday: Bool, isFuture: Bool, style: CO2DayStyle) -> String {
        let day = calendar.component(.day, from: date)
        if isFuture { return "\(day), future" }
        var parts = ["\(day)", style.accessibilityLabel]
        if isToday { parts.append(String(localized: "Today")) }
        return parts.joined(separator: ", ")
    }
}

private struct SummaryTile: View {
    let title: LocalizedStringKey
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2).foregroundStyle(.secondary)
            Text(value)
                .font(.emi(.title3))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    NavigationStack { CalendarHeatmapView() }
}
