//
//  PersonalTips.swift
//  trackCO2
//

import Foundation
import FoundationModels
import SwiftUI

/// A tip worded by the on-device model. The saving is always calculated by the app, never by the model.
struct PersonalTip: Codable, Identifiable, Equatable {
    let kind: BestStep.Kind
    let steps: [String]
    let savesKg: Double
    var id: String { kind.rawValue }
}

/// What the model may know about someone. Described in words, so there are no figures for it to repeat wrongly.
struct TipContext {
    let options: [BestStep]
    /// What someone does, by type of entry.
    private let byType: [ActivityEmissionType: String]
    let about: [String]
    var habits: [String] { Array(byType.values) + about }

    /// The entries behind a tip, stated by the app so the figures are always right.
    private let totals: [ActivityEmissionType: (count: Int, kg: Double)]

    private func source(of kind: BestStep.Kind) -> ActivityEmissionType? {
        switch kind {
        case .train, .walk, .share: return totals[.car] == nil ? .motorcycle : .car
        case .beef: return .beef
        case .flight: return .airplane
        case .gas: return .naturalGas
        }
    }

    func habit(for kind: BestStep.Kind) -> String? { source(of: kind).flatMap { byType[$0] } }

    /// "Last 4 weeks: Car Travel 14×, 45.2 kg CO₂e"
    func fact(for kind: BestStep.Kind) -> String? {
        guard let type = source(of: kind), let total = totals[type] else { return nil }
        return String(format: String(localized: "ai.fact"), type.localizedDefaultName, "\(total.count)", TripFormat.kg(total.kg))
    }

    init(events: [ActivityEvent], profile: FootprintProfile, now: Date = .now) {
        options = Array(BestStep.options(events: events, profile: profile, now: now).prefix(3))
        let start = now.addingTimeInterval(-28 * 86_400)
        let recent = events.filter { $0.createdAt >= start && $0.createdAt <= now }
        let calendar = Calendar.current

        func habit(_ type: ActivityEmissionType, _ name: String, unit: (Double) -> String) -> String? {
            let own = recent.filter { $0.activity?.type == type }
            guard !own.isEmpty else { return nil }
            let often = own.count >= 16 ? "almost daily" : own.count >= 6 ? "several times a week" : "now and then"
            let weekend = own.filter { calendar.isDateInWeekend($0.createdAt) }.count
            let days = weekend * 2 > own.count ? "mostly at weekends" : weekend == 0 ? "only on weekdays" : "on weekdays and weekends"
            let mornings = own.filter { calendar.component(.hour, from: $0.createdAt) < 12 }.count
            let time = mornings * 2 > own.count ? "mostly in the morning" : "mostly in the afternoon or evening"
            let average = own.reduce(0) { $0 + $1.quantity } / Double(own.count)
            return "\(name): \(often), \(days), \(time), \(unit(average))"
        }
        func trip(_ km: Double) -> String {
            km < 5 ? "short trips that could be cycled" : km < 25 ? "medium trips, longer than a comfortable bike ride" : "long trips"
        }
        func portion(_ kg: Double) -> String { kg > 0.25 ? "large portions" : "normal portions" }

        var found: [ActivityEmissionType: String] = [:]
        found[.car] = habit(.car, "Drives a car", unit: trip)
        found[.motorcycle] = habit(.motorcycle, "Rides a motorcycle", unit: trip)
        found[.airplane] = habit(.airplane, "Flies", unit: { $0 < 1_500 ? "short flights" : "long flights" })
        found[.beef] = habit(.beef, "Eats beef", unit: portion)
        byType = found
        totals = Dictionary(grouping: recent.filter { $0.activity != nil }) { $0.activity!.type }
            .mapValues { ($0.count, $0.reduce(0) { $0 + $1.emittedKg }) }

        var lines = ["Lives in \(Locale(identifier: "en").localizedString(forRegionCode: profile.countryCode) ?? "Europe")"]
        if recent.contains(where: { $0.activity?.type == .train }) { lines.append("Already takes the train sometimes") }
        if recent.contains(where: { $0.activity?.type == .biking }) { lines.append("Already cycles sometimes") }
        if recent.contains(where: { $0.activity?.type == .chicken }) { lines.append("Already eats chicken sometimes") }
        if profile.car == .none { lines.append("Has no car") } else if profile.passengers > 1 { lines.append("Usually shares the car") }
        about = lines
    }

    /// Tips are only rewritten when the day, the language or the options change.
    func cacheKey(now: Date = .now) -> String {
        let day = now.formatted(.iso8601.year().month().day())
        return ([day, Locale.current.identifier] + options.map(\.id)).joined(separator: "|")
    }
}

enum PersonalTipFilter {
    /// Figures from the model can't be trusted, so a text with any number is dropped. "CO2" is fine.
    static func isSafe(_ text: String) -> Bool {
        let clean = text.replacingOccurrences(of: "CO2", with: "").replacingOccurrences(of: "CO₂", with: "")
        return !clean.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !clean.unicodeScalars.contains { $0.properties.numericType != nil }
    }
}

@available(iOS 26.0, *)
@Generable
private enum TipOption: String, CaseIterable {
    case train, walk, share, beef, flight, gas
}

@available(iOS 26.0, *)
@Generable
private struct TipDraft {
    let option: TipOption
    @Guide(description: "specific actions, one full sentence each", .count(3))
    let actions: [String]
}

@available(iOS 26.0, *)
@Generable
private struct ActionDraft {
    @Guide(description: "specific actions, one full sentence each", .count(3))
    let actions: [String]
}

@available(iOS 26.0, *)
@Generable
private struct TipDrafts {
    @Guide(description: "one per allowed option", .maximumCount(3))
    let tips: [TipDraft]
}

@available(iOS 26.0, *)
enum PersonalTipWriter {
    static func meaning(_ kind: BestStep.Kind) -> String {
        switch kind {
        case .train: return "take the train or public transport instead of the car for one usual trip"
        case .walk: return "walk or cycle one short trip instead of driving"
        case .share: return "share a car ride with someone"
        case .beef: return "swap one beef meal for chicken or beans"
        case .flight: return "take the train instead of one short flight"
        case .gas: return "turn the heating down by one degree"
        }
    }

    /// Checked ideas the model can pick from and adapt, so it doesn't pad a tip with things that don't cut CO2.
    static func ideas(_ kind: BestStep.Kind) -> String {
        switch kind {
        case .train: return "pick the car trip you repeat most; compare door-to-door time with the train or bus; save the departure times; use park and ride if the station is far; use the travel time to read or rest"
        case .walk: return "pick the shortest drive you repeat; keep the bike or walking shoes ready by the door; combine errands in one walk; try a quieter street; allow a little extra time"
        case .share: return "ask a colleague, neighbour or friend with the same route; agree on a fixed day; share the fuel cost; pick a meeting point on the way"
        case .beef: return "choose the usual beef meal to change; use beans or lentils in chilli, ragù or burgers; use chicken in stir-fries or stews; buy the replacement before the day comes; keep beef for occasions you really enjoy"
        case .flight: return "look for a direct or night train; book the train early; choose a closer destination; combine two short trips into one longer stay"
        case .gas: return "lower the thermostat by one degree and wear a layer; lower it more at night; close doors of unused rooms; keep radiators free of furniture; bleed radiators that stay cold"
        }
    }

    /// Capital letter at the start, one full stop at the end.
    private static func sentence(_ text: String) -> String {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let end = clean.last.map { ".!?…".contains($0) } == true ? "" : "."
        return clean.prefix(1).uppercased() + clean.dropFirst() + end
    }

    private static func session() -> LanguageModelSession {
        let language = Locale(identifier: "en").localizedString(forIdentifier: Bundle.main.preferredLocalizations.first ?? "en") ?? "English"
        // The same form of address as the rest of the app.
        let address = switch Locale.current.language.languageCode?.identifier {
        case "en": "Address the user as \"you\"."
        case "fr": "Address the user as \"vous\", with imperative verbs."
        case "pt": "Address the user as \"você\", with imperative verbs."
        default: "Address the user directly in the informal singular (like tu, du, je), with imperative verbs."
        }
        return LanguageModelSession {
            """
            You are Emi, a kind and practical coach who helps the user cut CO2 emissions in daily life.
            Write natural, correct \(language), as a native speaker would. \(address)
            Only use what the habits say. Do not invent facts, places, prices or amounts, and promise no benefit other than less CO2.
            Each action must directly help with its own option. Pick the ideas that suit the habit, reword them for the user and say when to do them.
            The option is new for the user: never say they already do it.
            Never write any number or percentage. Never blame the user.
            """
        }
    }

    /// Three ideas for one goal, for example an activity that went up this week.
    static func actions(goal: String, ideas: String) async throws -> [String] {
        let prompt = """
        Goal: \(goal)
        Ideas: \(ideas)

        Write specific actions the user can take next week to reach this goal.
        """
        let draft = try await session().respond(to: prompt, generating: ActionDraft.self).content
        return draft.actions.filter(PersonalTipFilter.isSafe).map(sentence)
    }

    static func write(_ context: TipContext) async throws -> [PersonalTip] {
        let options = context.options.map { option in
            """
            Option \(option.kind.rawValue): \(meaning(option.kind))
            Habit it changes: \(context.habit(for: option.kind) ?? "not logged yet")
            Ideas: \(ideas(option.kind))
            """
        }
        let prompt = """
        About the user: \(context.about.joined(separator: ". "))

        \(options.joined(separator: "\n\n"))

        Write one detailed tip for each option, in this order.
        """
        let drafts = try await session().respond(to: prompt, generating: TipDrafts.self).content.tips
        return context.options.compactMap { option in
            guard let draft = drafts.first(where: { $0.option.rawValue == option.kind.rawValue }) else { return nil }
            let steps = draft.actions.filter(PersonalTipFilter.isSafe).map(sentence)
            guard !steps.isEmpty else { return nil }
            return PersonalTip(kind: option.kind, steps: steps, savesKg: option.savesKg)
        }
    }
}

/// Tips section for iPhones with Apple Intelligence. Shows nothing on other devices.
@available(iOS 26.0, *)
struct PersonalTipsSection: View {
    let events: [ActivityEvent]

    private struct Cached: Codable { let key: String; let tips: [PersonalTip] }
    @AppStorage("personalTips") private var stored = Data()
    @State private var isWriting = false
    @State private var failed = false
    @State private var request = 0

    private let model = SystemLanguageModel.default

    var body: some View {
        switch model.availability {
        case .available where model.supportsLocale():
            tips
        case .unavailable(.appleIntelligenceNotEnabled):
            Section("ai.title") { Text("ai.enable").font(.subheadline).foregroundStyle(.secondary) }
        default:
            EmptyView()
        }
    }

    private var tips: some View {
        let context = TipContext(events: events, profile: .current)
        let cached = try? JSONDecoder().decode(Cached.self, from: stored)
        let current = cached?.key == context.cacheKey() ? cached?.tips ?? [] : []

        return Section {
            if isWriting {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("ai.writing").foregroundStyle(.secondary)
                }
            } else if failed {
                Text("ai.failed").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(current) { tip in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(verbatim: tip.kind.emoji).font(.title2)
                        Text(verbatim: tip.kind.title).font(.emi(.headline, .bold))
                    }
                    if let fact = context.fact(for: tip.kind) {
                        Text(verbatim: fact).font(.subheadline).foregroundStyle(.secondary)
                    }
                    ForEach(tip.steps, id: \.self) { step in
                        Label { Text(verbatim: step) } icon: { Image(systemName: "checkmark").foregroundStyle(.green) }
                            .font(.subheadline)
                    }
                    Text(verbatim: String(format: String(localized: "step.saves"), TripFormat.kg(tip.savesKg)))
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.green)
                }
                .padding(.vertical, 4)
            }
            if !isWriting {
                Button { request += 1 } label: { Label("ai.again", systemImage: "arrow.clockwise") }
            }
        } header: {
            Label("ai.title", systemImage: "sparkles")
        } footer: {
            Text("ai.note")
        }
        .task(id: request) {
            guard request > 0 || current.isEmpty else { return }
            isWriting = true
            failed = false
            defer { isWriting = false }
            do {
                let written = try await PersonalTipWriter.write(context)
                failed = written.isEmpty
                if !written.isEmpty { stored = (try? JSONEncoder().encode(Cached(key: context.cacheKey(), tips: written))) ?? Data() }
            } catch is CancellationError {
            } catch {
                failed = current.isEmpty
            }
        }
    }
}
