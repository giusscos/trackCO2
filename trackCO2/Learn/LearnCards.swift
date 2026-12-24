//
//  LearnCards.swift
//  trackCO2
//

import SwiftData
import SwiftUI

// MARK: - Best step

struct BestStepCard: View {
    @Query private var events: [ActivityEvent]
    @AppStorage(StepCommitment.storageKey) private var stored = Data()
    @State private var skipped = 0

    private var commitment: StepCommitment? { try? JSONDecoder().decode(StepCommitment.self, from: stored) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("step.header").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            if let commitment {
                active(commitment)
            } else {
                suggestion
            }
        }
        .homeCard()
        .sensoryFeedback(.success, trigger: stored)
    }

    @ViewBuilder
    private var suggestion: some View {
        let options = BestStep.options(events: events, profile: .current)
        let step = options[skipped % options.count]
        row(emoji: step.kind.emoji, title: step.kind.title,
            detail: String(format: String(localized: "step.saves"), TripFormat.kg(step.savesKg)))
        HStack(spacing: 10) {
            Button("step.accept") {
                save(StepCommitment(kind: step.kind, events: events))
            }
            .buttonStyle(.borderedProminent)
            .foregroundStyle(Color(.systemBackground))
            if options.count > 1 {
                Button("step.other") { withAnimation { skipped += 1 } }
                    .buttonStyle(.bordered)
            }
        }
        .buttonBorderShape(.capsule)
        .font(.subheadline.weight(.semibold))
    }

    @ViewBuilder
    private func active(_ commitment: StepCommitment) -> some View {
        switch commitment.result(events: events) {
        case .running(let until):
            row(emoji: commitment.kind.emoji, title: commitment.kind.title,
                detail: String(format: String(localized: "step.check"), until.formatted(.dateTime.weekday(.wide).day().month())))
        case .worked(let less):
            row(emoji: "🎉", title: commitment.kind.title,
                detail: String(format: String(localized: "step.worked"), TripFormat.kg(less)))
            nextButton
        case .noDrop:
            row(emoji: commitment.kind.emoji, title: commitment.kind.title, detail: String(localized: "step.flat"))
            nextButton
        case .noData:
            row(emoji: commitment.kind.emoji, title: commitment.kind.title, detail: String(localized: "step.nodata"))
            nextButton
        }
    }

    private var nextButton: some View {
        Button("step.next") { withAnimation { stored = Data() } }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .font(.subheadline.weight(.semibold))
    }

    private func row(emoji: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(verbatim: emoji).font(.system(size: 44))
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: title).font(.emi(.title3))
                Text(verbatim: detail).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func save(_ commitment: StepCommitment) {
        withAnimation { stored = (try? JSONEncoder().encode(commitment)) ?? Data() }
    }
}

// MARK: - Lesson

struct LessonCard: View {
    @Query(sort: \ActivityEvent.createdAt, order: .reverse) private var events: [ActivityEvent]
    /// Comma-separated ids, oldest first.
    @AppStorage("readLessons") private var readRaw = ""

    private var read: [String] { readRaw.split(separator: ",").map(String.init) }

    var body: some View {
        let lesson = Lesson.next(recentTypes: events.prefix(20).compactMap { $0.activity?.type }, read: read)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                MascotFace(mascot: lesson.mascot, width: 60)
                VStack(alignment: .leading, spacing: 2) {
                    Text("lesson.header").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Text(verbatim: lesson.title).font(.emi(.title3))
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            Text(verbatim: lesson.body)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                if let source = lesson.source { SourceLink(source: source) }
                Spacer()
                Button("lesson.done") {
                    withAnimation { readRaw = (read.filter { $0 != lesson.id } + [lesson.id]).joined(separator: ",") }
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .font(.subheadline.weight(.semibold))
            }
        }
        .homeCard()
        .id(lesson.id)
        .transition(.opacity)
    }
}

struct SourceLink: View {
    let source: EmissionSource

    var body: some View {
        Link(destination: source.url) {
            Text(verbatim: String(format: String(localized: "insight.source"), "\(source.name), \(source.year)"))
                .font(.caption2)
                .underline()
                .multilineTextAlignment(.leading)
        }
        .foregroundStyle(.secondary)
    }
}

// MARK: - Entry insight

/// What an amount means, one better alternative, and where the number comes from.
struct EntryInsightView: View {
    let type: ActivityEmissionType
    let factor: Double
    let quantity: Double

    private var kg: Double { factor * quantity }

    private var alternative: ActivityEmissionType? {
        switch type {
        case .car, .motorcycle, .airplane, .bus: return .train
        case .beef: return .chicken
        case .chicken: return .vegetables
        default: return nil
        }
    }

    private var lines: [String] {
        guard quantity > 0 else { return [] }
        var lines: [String] = []
        if kg < 0 {
            lines.append(String(localized: "insight.avoided"))
        } else if type != .car {
            let km = kg / EmissionCatalog.petrolKgPerKm
            lines.append(String(format: String(localized: "insight.equals"), DistanceFormat.string(km: km)))
        }
        if let alternative {
            let other = EmissionCatalog.factor(for: alternative) * quantity
            if other < kg {
                lines.append(String(
                    format: String(localized: "insight.better"),
                    "\(alternative.emoji) \(alternative.localizedDefaultName)", TripFormat.kg(other), TripFormat.kg(kg - other)
                ))
            }
        }
        return lines
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(lines, id: \.self) { line in
                Text(verbatim: line).font(.subheadline)
            }
            if abs(factor - EmissionCatalog.factor(for: type)) > 0.0001 {
                Text("insight.custom").font(.caption2).foregroundStyle(.secondary)
            } else if let source = EmissionCatalog.source(for: type) {
                SourceLink(source: source)
            } else {
                Text("insight.estimate").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct EntryDetailView: View {
    let event: ActivityEvent

    var body: some View {
        List { EntrySections(event: event) }
            .navigationTitle(event.activity?.displayName ?? "")
            .navigationBarTitleDisplayMode(.inline)
    }
}

struct EntrySections: View {
    let event: ActivityEvent

    var body: some View {
        if let activity = event.activity {
            Section {
                HStack(spacing: 14) {
                    Text(activity.type.emoji).font(.system(size: 56))
                    VStack(alignment: .leading) {
                        Text(event.signedKg < 0
                             ? String(format: String(localized: "amount.avoided"), TripFormat.kg(event.avoidedKg))
                             : TripFormat.kg(event.emittedKg) + " CO₂e")
                            .font(.emi(.largeTitle))
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .foregroundStyle(event.signedKg < 0 ? .green : .primary)
                        Text(verbatim: activity.quantityUnit == .km
                             ? DistanceFormat.string(km: event.quantity)
                             : "\(event.quantity.formatted(.number.precision(.fractionLength(0...2)))) \(activity.quantityUnit.rawValue)")
                            .foregroundStyle(.secondary)
                    }
                }
                Text(event.createdAt.formatted(date: .long, time: .shortened)).foregroundStyle(.secondary)
            }
            Section {
                EntryInsightView(type: activity.type, factor: event.factor ?? activity.co2Emission, quantity: event.quantity)
            }
        }
    }
}
