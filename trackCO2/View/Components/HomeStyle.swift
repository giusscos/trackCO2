//
//  HomeStyle.swift
//  trackCO2
//

import SwiftUI

/// The bold look shared by the Home cards and the widgets: white cards, one heavy number, thick capsules.
extension View {
    func homeCard(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

extension Font {
    /// The app's bold voice: rounded and heavy, for numbers and titles.
    static func emi(_ style: Font.TextStyle, _ weight: Font.Weight = .heavy) -> Font {
        .system(style, design: .rounded, weight: weight)
    }
}

/// Emoji or symbol in a soft circle, the same in every list.
struct RoundIcon: View {
    var emoji: String?
    var symbol: String?
    var color: Color = .secondary

    var body: some View {
        Group {
            if let emoji { Text(verbatim: emoji).font(.title2) }
            if let symbol { Image(systemName: symbol).font(.body.weight(.bold)).foregroundStyle(color) }
        }
        .frame(width: 44, height: 44)
        .background(color.opacity(0.12), in: Circle())
        .accessibilityHidden(true)
    }
}

/// Quiet title, so the number below it stands out.
struct CardHeader: View {
    let title: LocalizedStringKey
    var opens = true

    var body: some View {
        HStack(spacing: 4) {
            Text(title)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
            if opens {
                Label("Navigate to", systemImage: "chevron.right").labelStyle(.iconOnly).font(.footnote.weight(.bold))
            }
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.secondary)
        .contentShape(Rectangle())
    }
}

struct BigNumber: View {
    let value: String
    var unit = ""
    var color: Color = .primary
    @ScaledMetric private var size: CGFloat

    init(_ value: String, unit: String = "", size: CGFloat = 40, color: Color = .primary) {
        self.value = value
        self.unit = unit
        self.color = color
        _size = ScaledMetric(wrappedValue: size, relativeTo: .title)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(verbatim: value)
                .font(.system(size: size, weight: .heavy, design: .rounded))
                .contentTransition(.numericText())
            if !unit.isEmpty {
                Text(verbatim: unit).font(.system(size: size * 0.42, weight: .bold, design: .rounded))
            }
        }
        .foregroundStyle(color)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .accessibilityElement(children: .combine)
    }

    /// One decimal only while it still tells something.
    static func kg(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(value < 100 ? 0...1 : 0...0)))
    }
}

struct ThickBar: View {
    let progress: Double
    let color: Color
    var height: CGFloat = 12

    var body: some View {
        GeometryReader { geo in
            Capsule().fill(.primary.opacity(0.08))
                .overlay(alignment: .leading) {
                    Capsule().fill(color)
                        .frame(width: max(geo.size.height, geo.size.width * min(1, progress)))
                        .animation(.spring(duration: 0.6), value: progress)
                }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
