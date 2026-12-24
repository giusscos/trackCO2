//
//  FootprintViews.swift
//  trackCO2
//

import Charts
import SwiftData
import SwiftUI

extension Double {
    /// "6.4 t"
    var tonnesText: String { formatted(.number.precision(.fractionLength(1))) + " t" }
}

/// The yearly estimate next to the national average.
struct FootprintComparison: View {
    let profile: FootprintProfile

    var body: some View {
        let estimate = FootprintEstimate(profile: profile)
        let average = profile.country.averageTonnes
        let top = max(estimate.totalTonnes, average ?? 0, 1)
        VStack(alignment: .leading, spacing: 12) {
            bar(String(localized: "footprint.you"), estimate.totalTonnes, top, .green)
            if let average {
                bar("\(profile.country.flag) \(profile.country.name)", average, top, .secondary)
            } else {
                bar("\(CountryData.europeanUnion.flag) \(CountryData.europeanUnion.name)", CountryData.europeanUnion.averageTonnes ?? 0, top, .secondary)
            }
        }
    }

    private func bar(_ label: String, _ tonnes: Double, _ top: Double, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(verbatim: label).font(.subheadline.weight(.semibold))
                Spacer()
                Text(verbatim: tonnes.tonnesText).font(.emi(.title2).monospacedDigit())
            }
            GeometryReader { geo in
                Capsule().fill(color.opacity(0.18))
                    .overlay(alignment: .leading) {
                        Capsule().fill(color).frame(width: max(8, geo.size.width * min(1, tonnes / top)))
                    }
            }
            .frame(height: 14)
        }
        .accessibilityElement(children: .combine)
    }
}

struct FootprintCard: View {
    @AppStorage("footprintProfile") private var stored = Data()

    var body: some View {
        NavigationLink {
            FootprintView()
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: "footprint.title")
                // Reading `stored` redraws the card when the profile changes.
                FootprintComparison(profile: stored.isEmpty ? FootprintProfile() : .current)
            }
            .homeCard()
        }
        .buttonStyle(.plain)
    }
}

struct FootprintView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var profile = FootprintProfile.current

    var body: some View {
        let estimate = FootprintEstimate(profile: profile)
        Form {
            Section {
                FootprintComparison(profile: profile).padding(.vertical, 6)
            } footer: {
                Text("footprint.note")
            }

            Section("footprint.parts") {
                ForEach(estimate.parts, id: \.part) { item in
                    HStack(spacing: 12) {
                        RoundIcon(emoji: item.part.emoji)
                        VStack(spacing: 6) {
                            HStack {
                                Text(verbatim: item.part.title).font(.subheadline.weight(.semibold))
                                Spacer()
                                Text(verbatim: (item.kg / 1000).tonnesText).font(.emi(.headline)).monospacedDigit()
                            }
                            ThickBar(progress: item.kg / max(estimate.parts.map(\.kg).max() ?? 1, 1), color: .blue, height: 8)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                NavigationLink {
                    PremiumGate(feature: .report) { ReportView() }
                } label: {
                    Label("report.title", systemImage: "chart.pie.fill")
                }
            }

            ProfileFields(profile: $profile)

            Section("sources.title") {
                ForEach(EmissionSource.all, id: \.self) { source in
                    SourceLink(source: source)
                }
                Text("sources.note").font(.caption).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("footprint.title")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: profile) { _, new in EmissionUpdater.apply(new, in: modelContext) }
    }
}

struct ProfileFields: View {
    @Binding var profile: FootprintProfile

    /// Miles per gallon × L/100 km. The US and UK gallons differ.
    private var mpgFactor: Double? {
        switch Locale.current.measurementSystem {
        case .us: return 235.215
        case .uk: return 282.481
        default: return nil
        }
    }

    var body: some View {
        Section("profile.title") {
            Picker("profile.country", selection: $profile.countryCode) {
                ForEach(CountryData.sortedByName) { country in
                    Text(verbatim: "\(country.flag) \(country.name)").tag(country.code)
                }
            }
            Picker("profile.car", selection: $profile.car) {
                ForEach(CarType.allCases) { Text(verbatim: $0.title).tag($0) }
            }
            if profile.car != .none {
                if profile.car.usesLiters {
                    HStack {
                        Group {
                        if let mpgFactor {
                            Text(verbatim: "MPG")
                            TextField("–", value: Binding(
                                get: { profile.litersPer100Km.map { (mpgFactor / max($0, 0.1)).rounded() } },
                                set: { mpg in profile.litersPer100Km = mpg.flatMap { $0 > 0 ? mpgFactor / $0 : nil } }
                            ), format: .number)
                        } else {
                            Text("profile.liters")
                            TextField("–", value: $profile.litersPer100Km, format: .number)
                        }
                        }
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                }
                Stepper(value: $profile.passengers, in: 1...7) {
                    LabeledContent("profile.passengers", value: "\(profile.passengers)")
                }
                Stepper(value: $profile.carKmPerWeek, in: 0...1500, step: 25) {
                    LabeledContent("profile.kmPerWeek", value: DistanceFormat.string(km: profile.carKmPerWeek))
                }
            }
            Picker("profile.diet", selection: $profile.diet) {
                ForEach(Diet.allCases) { Text(verbatim: $0.title).tag($0) }
            }
            Picker("profile.heating", selection: $profile.heating) {
                ForEach(Heating.allCases) { Text(verbatim: $0.title).tag($0) }
            }
            Stepper(value: $profile.shortFlightsPerYear, in: 0...50) {
                LabeledContent("profile.shortFlights", value: "\(profile.shortFlightsPerYear)")
            }
            Stepper(value: $profile.longFlightsPerYear, in: 0...50) {
                LabeledContent("profile.longFlights", value: "\(profile.longFlightsPerYear)")
            }
        }
    }
}

// MARK: - Report (Emi+)

struct ReportView: View {
    @Query private var events: [ActivityEvent]

    enum Group: String, CaseIterable, Identifiable {
        case transport, food, home
        var id: String { rawValue }
        var title: String {
            switch self {
            case .transport: return String(localized: "report.transport")
            case .food: return String(localized: "estimate.food")
            case .home: return String(localized: "report.home")
            }
        }
        var color: Color {
            switch self {
            case .transport: return .blue
            case .food: return .orange
            case .home: return .purple
            }
        }
        static func of(_ type: ActivityEmissionType) -> Group {
            switch type.category {
            case .transport: return .transport
            case .food: return .food
            case .energy, .reduction: return .home
            }
        }
    }

    struct Bar: Identifiable {
        let month: Date
        let group: Group
        let kg: Double
        var id: String { "\(month.timeIntervalSince1970)-\(group.rawValue)" }
    }

    private var months: [Date] {
        let calendar = Calendar.current
        let this = calendar.dateInterval(of: .month, for: .now)?.start ?? .now
        return (0..<6).reversed().compactMap { calendar.date(byAdding: .month, value: -$0, to: this) }
    }

    private func kg(_ group: Group, in month: Date) -> Double {
        events
            .filter { Calendar.current.isDate($0.createdAt, equalTo: month, toGranularity: .month) }
            .filter { $0.activity.map { Group.of($0.type) == group } ?? false }
            .reduce(0) { $0 + $1.emittedKg }
    }

    var body: some View {
        let months = months
        let bars = months.flatMap { month in Group.allCases.map { Bar(month: month, group: $0, kg: kg($0, in: month)) } }
        List {
            Section("report.sixMonths") {
                BigNumber(BigNumber.kg(bars.reduce(0) { $0 + $1.kg }), unit: "kg", size: 48)
                    .listRowSeparator(.hidden)
                Chart(bars) { bar in
                    BarMark(x: .value("Month", bar.month, unit: .month), y: .value("kg", bar.kg), width: .fixed(26))
                        .cornerRadius(6)
                        .foregroundStyle(by: .value("Group", bar.group.title))
                }
                .chartForegroundStyleScale(domain: Group.allCases.map(\.title), range: Group.allCases.map(\.color))
                .frame(height: 220)
                .padding(.vertical, 8)
            }
            Section("report.thisMonth") {
                ForEach(Group.allCases) { group in
                    let now = bars.first { $0.month == months.last && $0.group == group }?.kg ?? 0
                    let before = bars.first { $0.month == months.dropLast().last && $0.group == group }?.kg ?? 0
                    HStack {
                        Capsule().fill(group.color).frame(width: 8, height: 36)
                        Text(verbatim: group.title).font(.subheadline.weight(.semibold))
                        Spacer()
                        VStack(alignment: .trailing) {
                            Text(verbatim: TripFormat.kg(now)).font(.emi(.title3)).monospacedDigit()
                            Text(verbatim: String(format: String(localized: "report.lastMonth"), TripFormat.kg(before)))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Section("report.biggest") {
                let top = events
                    .filter { Calendar.current.isDate($0.createdAt, equalTo: .now, toGranularity: .month) && $0.emittedKg > 0 }
                    .sorted { $0.emittedKg > $1.emittedKg }
                    .prefix(5)
                ForEach(Array(top)) { event in
                    NavigationLink {
                        EntryDetailView(event: event)
                    } label: {
                        HStack {
                            RoundIcon(emoji: event.activity?.type.emoji)
                            Text(verbatim: event.activity?.displayName ?? "").font(.subheadline.weight(.semibold))
                            Spacer()
                            Text(verbatim: TripFormat.kg(event.emittedKg)).font(.emi(.headline))
                        }
                    }
                }
            }
        }
        .navigationTitle("report.title")
        .navigationBarTitleDisplayMode(.inline)
    }
}
