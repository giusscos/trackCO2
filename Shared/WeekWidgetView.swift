//
//  WeekWidgetView.swift
//  Shared by the widget extension and the app's debug screen
//

import SwiftUI
import WidgetKit

extension Bundle {
    /// The widget's own texts, also when the app draws the widget for a layout check.
    static let emiWidgets: Bundle = {
        guard Bundle.main.bundleURL.pathExtension != "appex",
              let plugIns = Bundle.main.builtInPlugInsURL,
              let bundle = Bundle(url: plugIns.appending(path: "EmiWidgets.appex")) else { return .main }
        return bundle
    }()
}

/// Emi, simplified for small sizes.
struct MiniCloud: View {
    let score: Double
    @Environment(\.widgetRenderingMode) private var mode

    private var fill: Color {
        switch score {
        case 0.6...: return Color(white: 0.97)
        case 0.3..<0.6: return Color(white: 0.75)
        default: return Color(white: 0.48)
        }
    }

    var body: some View {
        let cloud = Image(systemName: "cloud.fill").resizable().scaledToFit()
        if mode != .fullColor {
            // Tinted Home Screens keep only the shape.
            cloud.widgetAccentable().accessibilityHidden(true)
        } else {
            cloud
                .foregroundStyle(.black)
                .overlay {
                    GeometryReader { geo in
                        let width = geo.size.width
                        let eye = width * 0.15
                        cloud
                            .foregroundStyle(fill)
                            .frame(width: width * 0.91)
                            .position(x: width * 0.5, y: geo.size.height * 0.5)
                        HStack(spacing: eye * 0.6) {
                            ForEach(0..<2, id: \.self) { _ in
                                Circle().fill(.black)
                                    .overlay(Circle().fill(.white).padding(eye * 0.12))
                                    .overlay(Circle().fill(.black).padding(eye * 0.3))
                                    .frame(width: eye, height: eye)
                            }
                        }
                        .position(x: width * 0.5, y: geo.size.height * 0.62)
                    }
                }
                .accessibilityHidden(true)
        }
    }
}

struct WeekWidgetView: View {
    let family: WidgetFamily
    let week: WidgetWeek
    @Environment(\.widgetRenderingMode) private var mode

    private var amount: String { week.differenceText }
    private var caption: String { week.caption }

    private func text(_ key: String) -> String { Bundle.emiWidgets.localizedString(forKey: key, value: nil, table: nil) }

    var body: some View {
        switch family {
        case .accessoryInline:
            Label("\(amount) kg \(caption)", systemImage: "cloud.fill")
        case .accessoryCircular:
            Gauge(value: week.progress) {
                Image(systemName: "cloud.fill")
            } currentValueLabel: {
                Text(verbatim: amount).fontWeight(.bold)
            }
            .gaugeStyle(.accessoryCircular)
            .accessibilityLabel(Text(verbatim: "\(amount) kg \(caption)"))
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: "\(amount) kg").font(.system(.title2, design: .rounded, weight: .heavy)).widgetAccentable()
                Text(verbatim: caption).font(.caption).lineLimit(1).minimumScaleFactor(0.8)
                Gauge(value: week.progress) { EmptyView() }.gaugeStyle(.accessoryLinearCapacity)
            }
        case .systemMedium:
            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 0) {
                    top(cloud: 64)
                    Spacer(minLength: 4)
                    number(44)
                }
                .frame(width: 132)
                VStack(spacing: 12) {
                    WeekBars(week: week)
                    actions
                }
            }
        case .systemLarge:
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    number(60)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 8) {
                        MiniCloud(score: week.score).frame(width: 78)
                        streak
                    }
                }
                WeekBars(week: week)
                if let step = week.step { stepRow(step) }
                actions
            }
        default:
            VStack(alignment: .leading, spacing: 0) {
                top(cloud: 66)
                Spacer(minLength: 4)
                number(48)
                progressBar.padding(.top, 8)
            }
        }
    }

    private func top(cloud width: CGFloat) -> some View {
        HStack(alignment: .top) {
            MiniCloud(score: week.score).frame(width: width)
            Spacer(minLength: 0)
            streak
        }
    }

    private func number(_ size: CGFloat) -> some View { WeekFigure(week: week, size: size) }

    private var progressBar: some View {
        GeometryReader { geo in
            Capsule().fill(.primary.opacity(0.1))
                .overlay(alignment: .leading) {
                    Capsule().fill(week.isOver ? .red : .green)
                        .frame(width: max(geo.size.height, geo.size.width * week.progress))
                        .widgetAccentable()
                }
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }

    /// Grey until something is logged today.
    @ViewBuilder private var streak: some View {
        switch week.streak {
        case .none: EmptyView()
        case .safe(let days): flame(days).foregroundStyle(.orange)
        case .atRisk(let days): flame(days).foregroundStyle(.secondary)
        }
    }

    private func flame(_ days: Int) -> some View {
        HStack(spacing: 2) {
            Image(systemName: "flame.fill")
            Text(verbatim: "\(days)")
        }
        .font(.system(.callout, design: .rounded, weight: .heavy))
    }

    private func stepRow(_ step: WidgetSnapshot.Step) -> some View {
        HStack(spacing: 12) {
            Text(verbatim: step.emoji).font(.system(size: 32))
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: step.title).font(.subheadline.weight(.bold)).lineLimit(2).minimumScaleFactor(0.85)
                Text(verbatim: step.saves).font(.footnote.weight(.semibold)).foregroundStyle(.green)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var actions: some View {
        HStack(spacing: 8) {
            action("widget.log", symbol: "plus", url: "claud://log", filled: true)
            action("widget.trip", symbol: "location.fill", url: "claud://trips", filled: false)
        }
    }

    @ViewBuilder
    private func action(_ key: String, symbol: String, url: String, filled: Bool) -> some View {
        let solid = filled && mode == .fullColor
        Link(destination: URL(string: url)!) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                Text(verbatim: text(key)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .font(.footnote.weight(.bold))
            .foregroundStyle(solid ? Color(.systemBackground) : .primary)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 34)
            .background(solid ? Color.primary : Color.primary.opacity(0.08), in: Capsule())
        }
    }
}

/// Seven thick capsules. Green within a day's share of the budget, orange above it.
struct WeekBars: View {
    let week: WidgetWeek
    var width: CGFloat = 12

    var body: some View {
        let top = max(week.days.map(\.kg).max() ?? 0, week.dailyBudget * 1.25, 0.1)
        HStack(spacing: 0) {
            ForEach(week.days, id: \.date) { day in
                let isToday = day.date == week.days.last?.date
                VStack(spacing: 4) {
                    GeometryReader { geo in
                        Capsule().fill(.primary.opacity(0.07))
                            .overlay(alignment: .bottom) {
                                if day.kg > 0 {
                                    Capsule()
                                        .fill(day.kg > week.dailyBudget ? .orange : .green)
                                        .frame(height: max(geo.size.width, geo.size.height * day.kg / top))
                                        .widgetAccentable()
                                }
                            }
                    }
                    .frame(width: width)
                    Text(day.date, format: .dateTime.weekday(.narrow))
                        .font(.caption2.weight(isToday ? .heavy : .medium))
                        .foregroundStyle(isToday ? .primary : .secondary)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement()
                .accessibilityLabel(Text(day.date, format: .dateTime.weekday(.wide)))
                .accessibilityValue(Text(verbatim: day.kg.formatted(.number.precision(.fractionLength(0...1))) + " kg"))
            }
        }
    }
}

/// The figure that helps to decide: what is still left, or how far over.
struct WeekFigure: View {
    let week: WidgetWeek
    let size: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(verbatim: week.differenceText)
                    .font(.system(size: size, weight: .heavy, design: .rounded))
                    .contentTransition(.numericText())
                Text(verbatim: "kg").font(.system(size: size * 0.42, weight: .bold, design: .rounded))
            }
            .foregroundStyle(week.isOver ? .red : .primary)
            .widgetAccentable()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            Text(verbatim: week.caption)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }
}

extension WidgetWeek {
    var differenceText: String { differenceKg.formatted(.number.precision(.fractionLength(0))) }

    var caption: String {
        let key = isEmpty ? "widget.empty" : isOver ? "widget.over" : "widget.left"
        let budget = budgetKg.formatted(.number.precision(.fractionLength(0))) + " kg"
        return String(format: Bundle.emiWidgets.localizedString(forKey: key, value: nil, table: nil), budget)
    }
}
