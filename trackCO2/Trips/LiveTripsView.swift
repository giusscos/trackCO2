//
//  LiveTripsView.swift
//  trackCO2
//

import StoreKit
import SwiftData
import SwiftUI

/// Trips tab: live tracking, the route planner and past trips.
struct LiveTripsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(Store.self) private var store
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview
    @Query(sort: \ActivityEvent.createdAt, order: .reverse) private var events: [ActivityEvent]
    @State private var tracker = TripTracker.shared
    @State private var confirmDiscard = false

    private struct PastTrip: Identifiable {
        let id: UUID
        let events: [ActivityEvent]
        var date: Date { events.first?.createdAt ?? .now }
        var km: Double { events.reduce(0) { $0 + $1.quantity } }
        var emitted: Double { events.reduce(0) { $0 + $1.emittedKg } }
        var avoided: Double { events.reduce(0) { $0 + $1.avoidedKg } }
    }

    private var pastTrips: [PastTrip] {
        Dictionary(grouping: events.filter { $0.tripID != nil }) { $0.tripID! }
            .map { PastTrip(id: $0.key, events: $0.value) }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    switch tracker.phase {
                    case .idle: startCard
                    case .tracking: trackingCard
                    case .review: reviewCard
                    }
                }

                Section {
                    Toggle(isOn: Binding(get: { tracker.detectsDrives }, set: { tracker.setDetectsDrives($0) })) {
                        Label("auto.title", systemImage: "car.badge.gearshape.fill").font(.emi(.headline, .bold))
                    }
                    if tracker.detectsDrives, tracker.needsAlways {
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                    }
                } footer: {
                    Text(tracker.detectsDrives && tracker.needsAlways ? "auto.always" : "auto.body")
                }

                if tracker.phase == .idle {
                    Section {
                        NavigationLink {
                            TripsView()
                                .navigationTitle("trip.planner.title")
                                .navigationBarTitleDisplayMode(.inline)
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("trip.planner.title").font(.emi(.headline, .bold))
                                    Text(plannerSubtitle).font(.caption).foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: "map.fill")
                            }
                        }
                    }
                }

                Section("trip.history") {
                    if pastTrips.isEmpty {
                        Text("trip.history.empty").foregroundStyle(.secondary)
                    }
                    ForEach(pastTrips) { trip in
                        NavigationLink { TripDetailView(events: trip.events) } label: { tripRow(trip) }
                            .swipeActions {
                                Button("Delete", role: .destructive) {
                                    trip.events.forEach(modelContext.delete)
                                }
                            }
                    }
                }
            }
            .navigationTitle("Trips")
            .animation(.spring(duration: 0.4), value: tracker.phase)
        }
        .confirmationDialog("trip.discard.confirm", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("trip.discard", role: .destructive) { tracker.discard() }
        }
    }

    private func askForReview() {
        Task {
            try? await Task.sleep(for: .seconds(AppReviewManager.promptDelay))
            let activities = (try? modelContext.fetch(FetchDescriptor<Activity>())) ?? []
            guard AppReviewManager.shouldRequestReview(activities: activities) else { return }
            requestReview()
            AppReviewManager.markReviewRequested()
        }
    }

    private var plannerSubtitle: String {
        store.hasPaid
            ? String(localized: "trip.planner.body")
            : String(format: String(localized: "trip.planner.left"), FreeComparisons.remaining)
    }

    // MARK: Cards

    private var startCard: some View {
        VStack(spacing: 14) {
            ClaudCloudView(color: ClaudHealth(score: 0.9).cloudBodyColor, baseEyeOpenness: 1, isHungry: false)
                .frame(width: 120, height: 92)
            Text("trip.start.title")
                .font(.emi(.title2))
                .multilineTextAlignment(.center)
            Text("trip.start.body")
                .font(.subheadline).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if tracker.locationDenied {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(.bordered)
                Text("trip.denied").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }

            bigButton("trip.start", symbol: "play.fill", color: .green) { tracker.start() }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var trackingCard: some View {
        VStack(spacing: 16) {
            HStack {
                Label(tracker.currentType.localizedDefaultName, systemImage: tracker.currentType.symbol)
                    .font(.emi(.headline, .bold))
                    .contentTransition(.symbolEffect(.replace))
                Spacer()
                Text(tracker.startedAt, style: .timer)
                    .monospacedDigit().foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
            }
            Text(TripFormat.km(tracker.distanceKm))
                .font(.system(size: 68, weight: .heavy, design: .rounded).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
                .animation(.default, value: tracker.distanceKm)
            amounts
            vehiclePicker(title: "trip.vehicle.now")
            bigButton("trip.stop", symbol: "stop.fill", color: .red) { tracker.stop() }
        }
        .padding(.vertical, 8)
    }

    private var reviewCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("trip.review.title").font(.emi(.title2))
            ForEach(tracker.legs) { leg in
                HStack {
                    Label(leg.type.localizedDefaultName, systemImage: leg.type.symbol)
                    Spacer()
                    Text(TripFormat.km(leg.km)).foregroundStyle(.secondary)
                    Text(TripFormat.signed(leg.signedKg))
                        .font(.emi(.subheadline))
                        .foregroundStyle(leg.signedKg > 0 ? .orange : .green)
                }
                .font(.subheadline)
            }
            if tracker.hasVehicleLeg { vehiclePicker(title: "trip.vehicle.which") }
            amounts
            bigButton("trip.save", symbol: "checkmark", color: .green) {
                tracker.save(in: modelContext)
                askForReview()
            }
            Button("trip.discard", role: .destructive) { confirmDiscard = true }
                .buttonStyle(.borderless)
                .frame(maxWidth: .infinity)
        }
        .padding(.vertical, 8)
    }

    private var amounts: some View {
        HStack(spacing: 10) {
            amountTile(tracker.emittedKg, "CO₂ emitted", .orange)
            amountTile(tracker.avoidedKg, "trip.avoided", .green)
        }
    }

    private func amountTile(_ kg: Double, _ label: LocalizedStringKey, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(TripFormat.kg(kg))
                .font(.emi(.title2).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(color)
            Text(label).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func vehiclePicker(title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            HStack(spacing: 8) {
                ForEach(TripTracker.vehicles) { type in
                    let selected = tracker.vehicle == type
                    Button {
                        tracker.vehicle = type
                    } label: {
                        Image(systemName: type.symbol)
                            .font(.title3.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .foregroundStyle(selected ? Color(.systemBackground) : .primary)
                            .background(selected ? Color.primary : Color.primary.opacity(0.07), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(type.localizedDefaultName)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .sensoryFeedback(.selection, trigger: tracker.vehicle)
    }

    private func bigButton(_ title: LocalizedStringKey, symbol: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.emi(.headline, .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 58)
                .background(color, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func tripRow(_ trip: PastTrip) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: -10) {
                ForEach(trip.events.prefix(3)) { event in
                    RoundIcon(symbol: event.activity?.type.symbol ?? "leaf.fill", color: event.signedKg > 0 ? .orange : .green)
                        .background(Color(.secondarySystemGroupedBackground), in: Circle())
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(TripFormat.km(trip.km)).font(.emi(.title3))
                Text(trip.date, format: .dateTime.day().month(.abbreviated).hour().minute())
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer()
            Text(TripFormat.signed(trip.emitted > 0 ? trip.emitted : -trip.avoided))
                .font(.emi(.subheadline))
                .foregroundStyle(trip.emitted > 0 ? .orange : .green)
        }
        .accessibilityElement(children: .combine)
    }
}

/// What each part of a trip meant, with its source and a better option.
struct TripDetailView: View {
    let events: [ActivityEvent]
    @Environment(\.modelContext) private var modelContext

    private func change(_ event: ActivityEvent, to type: ActivityEmissionType) {
        event.activity = TripTracker.activity(for: type, in: modelContext)
        event.factor = EmissionCatalog.factor(for: type)
        try? modelContext.save()
    }

    var body: some View {
        List {
            ForEach(events) { event in
                EntrySections(event: event)
                if let type = event.activity?.type, TripTracker.vehicles.contains(type) {
                    Section {
                        Picker("trip.vehicle.label", selection: Binding(get: { type }, set: { change(event, to: $0) })) {
                            ForEach(TripTracker.vehicles) { Text(verbatim: $0.localizedDefaultName).tag($0) }
                        }
                    }
                }
            }
        }
        .navigationTitle(events.first?.createdAt.formatted(date: .abbreviated, time: .shortened) ?? "")
        .navigationBarTitleDisplayMode(.inline)
    }
}

enum TripFormat {
    static func km(_ value: Double) -> String {
        DistanceFormat.string(km: value)
    }

    static func kg(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(value < 10 ? 2 : 0))) + " kg"
    }

    /// "+1.20 kg" when emitted, "0.40 kg avoided" when avoided.
    static func signed(_ value: Double) -> String {
        value > 0 ? "+" + kg(value) : String(format: String(localized: "amount.avoided"), kg(-value))
    }
}

/// Route comparisons free users can try before Emi+.
enum FreeComparisons {
    static let limit = 3
    private static let key = "freeRouteComparisonsUsed"

    static var remaining: Int { max(0, limit - UserDefaults.standard.integer(forKey: key)) }
    static func use() { UserDefaults.standard.set(UserDefaults.standard.integer(forKey: key) + 1, forKey: key) }
}
