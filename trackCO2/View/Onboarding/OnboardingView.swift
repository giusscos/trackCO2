//
//  OnboardingView.swift
//  trackCO2
//

import HealthKit
import HealthKitUI
import SwiftData
import SwiftUI

struct OnboardingView: View {
    private enum Step: Int, CaseIterable {
        case welcome, travel, home, result, firstLog, trip, streak, paywall
    }

    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage("skippedHealthInOnboarding") private var skippedHealthInOnboarding = false

    @State private var step: Step = .welcome
    @State private var isMovingForward = true
    @State private var isHealthConnected = false
    @State private var profile = FootprintProfile.current
    @Environment(\.modelContext) private var modelContext

    /// Steps shown with progress dots; the paywall stands on its own.
    private var progressSteps: [Step] { Step.allCases.filter { $0 != .paywall } }

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground).ignoresSafeArea()

            if step == .paywall {
                PaywallView(
                    onPurchaseComplete: finishOnboarding,
                    onClose: finishOnboarding
                )
                .transition(pageTransition)
            } else {
                VStack(spacing: 0) {
                    topBar
                    page
                        .id(step)
                        .transition(pageTransition)
                }
            }
        }
        .animation(.spring(duration: 0.45, bounce: 0.15), value: step)
        #if DEBUG
        .onAppear { step = Step(rawValue: UserDefaults.standard.integer(forKey: "onboardingStep")) ?? .welcome }
        #endif
    }

    private var pageTransition: AnyTransition {
        .asymmetric(
            insertion: .move(edge: isMovingForward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: isMovingForward ? .leading : .trailing).combined(with: .opacity)
        )
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                goBack()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.emi(.headline, .bold))
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .foregroundStyle(.primary)
            .opacity(step == .welcome ? 0 : 1)
            .disabled(step == .welcome)
            .accessibilityLabel(Text("onboarding.back"))

            HStack(spacing: 6) {
                ForEach(progressSteps, id: \.self) { item in
                    Capsule()
                        .fill(item.rawValue <= step.rawValue ? Color.primary : Color.secondary.opacity(0.25))
                        .frame(height: 5)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: step)

            Color.clear.frame(width: 36, height: 36)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    @ViewBuilder
    private var page: some View {
        switch step {
        case .welcome:
            OnboardingWelcomeStep(onNext: goForward)
        case .travel:
            OnboardingTravelStep(profile: $profile, onNext: goForward)
        case .home:
            OnboardingHomeStep(profile: $profile) {
                EmissionUpdater.apply(profile, in: modelContext)
                goForward()
            }
        case .result:
            OnboardingResultStep(profile: profile, onNext: goForward)
        case .firstLog:
            OnboardingFirstLogStep(onNext: goForward)
        case .trip:
            OnboardingTripStep(onNext: goForward)
        case .streak:
            OnboardingStreakStep(isHealthConnected: $isHealthConnected, onNext: goForward)
        case .paywall:
            EmptyView()
        }
    }

    private func goForward() {
        guard let next = Step(rawValue: step.rawValue + 1) else { return }
        isMovingForward = true
        step = next
    }

    private func goBack() {
        guard let previous = Step(rawValue: step.rawValue - 1) else { return }
        isMovingForward = false
        step = previous
    }

    @MainActor
    private func finishOnboarding() {
        // Home asks for Health access on launch; respect a skip made here.
        skippedHealthInOnboarding = !isHealthConnected
        hasCompletedOnboarding = true
    }
}

// MARK: - Shared Layout

/// Emi with a speech bubble above, used at the top of every step.
private struct OnboardingClaud: View {
    let score: Double
    let message: String
    var scale: CGFloat = 1.3

    private var health: ClaudHealth { ClaudHealth(score: score) }

    var body: some View {
        VStack(spacing: 6) {
            SpeechBubble(text: message, tailDirection: .down)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 280)
                .id(message)
                .transition(.scale(scale: 0.85, anchor: .bottom).combined(with: .opacity))

            ClaudCloudView(
                color: health.cloudBodyColor,
                baseEyeOpenness: health.baseEyeOpenness,
                isHungry: false
            )
            .scaleEffect(scale)
            .frame(width: 120 * scale, height: 96 * scale)
        }
        .animation(.spring(duration: 0.4, bounce: 0.3), value: message)
        .animation(.easeInOut(duration: 0.6), value: score)
    }
}

private struct OnboardingStepLayout<Header: View, Content: View, Footer: View>: View {
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    @ViewBuilder let header: () -> Header
    @ViewBuilder let content: () -> Content
    @ViewBuilder let footer: () -> Footer

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    header()
                        .padding(.top, 12)

                    VStack(spacing: 8) {
                        Text(title)
                            .font(.emi(.largeTitle))
                        Text(message)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .multilineTextAlignment(.center)

                    content()
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            }

            VStack(spacing: 6) {
                footer()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
        }
    }
}

private struct OnboardingPrimaryButton: View {
    let title: LocalizedStringKey
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.emi(.headline, .bold))
                .foregroundStyle(Color(.systemBackground))
                .frame(maxWidth: .infinity)
                .frame(height: 58)
                .background(Color.accentColor.opacity(isEnabled ? 1 : 0.3), in: Capsule())
        }
        .disabled(!isEnabled)
        .animation(.easeInOut(duration: 0.2), value: isEnabled)
    }
}

private struct OnboardingSecondaryButton: View {
    let title: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
        }
    }
}

/// A selectable row card in Claud's material style.
private struct OnboardingOptionCard<Trailing: View>: View {
    let emoji: String
    let title: String
    var subtitle: String? = nil
    let isSelected: Bool
    @ViewBuilder let trailing: () -> Trailing
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(verbatim: emoji)
                    .font(.title2)
                    .frame(width: 44, height: 44)
                    .background(Color.secondary.opacity(0.1), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: title)
                        .font(.emi(.headline, .bold))
                    if let subtitle {
                        Text(verbatim: subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                trailing()
            }
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(isSelected ? Color.primary : .clear, lineWidth: 2.5)
            }
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}

// MARK: - 1. Welcome

private struct OnboardingWelcomeStep: View {
    let onNext: () -> Void

    var body: some View {
        OnboardingStepLayout(
            title: "onboarding.welcome.title",
            message: "onboarding.welcome.body",
            header: {
                OnboardingClaud(
                    score: 0.85,
                    message: String(localized: "onboarding.welcome.bubble"),
                    scale: 1.6
                )
            },
            content: { EmptyView() },
            footer: {
                OnboardingPrimaryButton(title: "Get Started", action: onNext)
            }
        )
    }
}

// MARK: - 2. Travel

/// One question with a menu, in the same card style as the other steps.
private struct OnboardingMenuCard<Value: Hashable & Identifiable>: View {
    let emoji: String
    let title: LocalizedStringKey
    let options: [Value]
    let label: (Value) -> String
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 12) {
            Text(verbatim: emoji).font(.title2)
                .frame(width: 44, height: 44)
                .background(Color.secondary.opacity(0.1), in: Circle())
            Text(title).font(.emi(.headline, .bold))
            Spacer()
            Menu {
                Picker(title, selection: $selection) {
                    ForEach(options) { Text(verbatim: label($0)).tag($0) }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(verbatim: label(selection)).multilineTextAlignment(.trailing)
                    Image(systemName: "chevron.up.chevron.down").font(.caption)
                }
                .font(.subheadline.weight(.semibold))
            }
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

private struct OnboardingStepperCard: View {
    let emoji: String
    let title: LocalizedStringKey
    let value: String
    let onStep: (Int) -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(verbatim: emoji).font(.title2)
                .frame(width: 44, height: 44)
                .background(Color.secondary.opacity(0.1), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.emi(.headline, .bold))
                Text(verbatim: value).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
            }
            Spacer()
            Stepper(title, onIncrement: { onStep(1) }, onDecrement: { onStep(-1) }).labelsHidden()
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

private struct OnboardingTravelStep: View {
    @Binding var profile: FootprintProfile
    let onNext: () -> Void

    var body: some View {
        OnboardingStepLayout(
            title: "onboarding.travel.title",
            message: "onboarding.travel.body",
            header: {
                OnboardingClaud(score: 0.75, message: String(localized: "onboarding.travel.bubble"), scale: 0.7)
            },
            content: {
                VStack(spacing: 10) {
                    OnboardingMenuCard(
                        emoji: profile.country.flag, title: "profile.country", options: CountryData.sortedByName,
                        label: \.name,
                        selection: Binding(get: { profile.country }, set: { profile.countryCode = $0.code })
                    )
                    OnboardingMenuCard(
                        emoji: "🚗", title: "profile.car", options: CarType.allCases,
                        label: \.title, selection: $profile.car
                    )
                    if profile.car != .none {
                        OnboardingStepperCard(emoji: "🛣️", title: "profile.kmPerWeek", value: DistanceFormat.string(km: profile.carKmPerWeek)) {
                            profile.carKmPerWeek = min(1500, max(0, profile.carKmPerWeek + Double($0) * 25))
                        }
                    }
                    OnboardingStepperCard(emoji: "✈️", title: "profile.shortFlights", value: "\(profile.shortFlightsPerYear)") {
                        profile.shortFlightsPerYear = min(50, max(0, profile.shortFlightsPerYear + $0))
                    }
                    OnboardingStepperCard(emoji: "🌏", title: "profile.longFlights", value: "\(profile.longFlightsPerYear)") {
                        profile.longFlightsPerYear = min(50, max(0, profile.longFlightsPerYear + $0))
                    }
                }
                .animation(.spring(duration: 0.3), value: profile.car)
            },
            footer: { OnboardingPrimaryButton(title: "Next", action: onNext) }
        )
    }
}

// MARK: - 3. Home and food

private struct OnboardingHomeStep: View {
    @Binding var profile: FootprintProfile
    let onNext: () -> Void

    var body: some View {
        OnboardingStepLayout(
            title: "onboarding.home.title",
            message: "onboarding.home.body",
            header: { MascotFace(mascot: .tri, width: 120) },
            content: {
                VStack(spacing: 10) {
                    ForEach(Diet.allCases) { diet in
                        OnboardingOptionCard(
                            emoji: diet.emoji, title: diet.title, isSelected: profile.diet == diet,
                            trailing: { EmptyView() },
                            action: { profile.diet = diet }
                        )
                    }
                    OnboardingMenuCard(
                        emoji: "🌡️", title: "profile.heating", options: Heating.allCases,
                        label: \.title, selection: $profile.heating
                    )
                }
            },
            footer: { OnboardingPrimaryButton(title: "onboarding.home.cta", action: onNext) }
        )
    }
}

// MARK: - 4. Estimate and weekly budget

private struct OnboardingResultStep: View {
    let profile: FootprintProfile
    let onNext: () -> Void

    @AppStorage("weeklyBudgetKg") private var weeklyBudgetKg: Double = 115.0
    @State private var cut = 0.2

    var body: some View {
        let estimate = FootprintEstimate(profile: profile)
        OnboardingStepLayout(
            title: "onboarding.result.title",
            message: "footprint.note",
            header: { MascotFace(mascot: .ert, width: 110) },
            content: {
                VStack(alignment: .leading, spacing: 16) {
                    FootprintComparison(profile: profile)
                        .padding()
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    // Goods are a flat assumption, so they never count as "your" biggest part.
                    if let top = estimate.parts.first(where: { $0.part != .goods }) {
                        Text(verbatim: String(format: String(localized: "onboarding.result.top"), "\(top.part.emoji) \(top.part.title)"))
                            .font(.emi(.headline, .bold))
                    }
                    Text("onboarding.budget.title").font(.emi(.headline, .bold))
                    HStack(spacing: 8) {
                        ForEach([0.1, 0.2, 0.3], id: \.self) { value in
                            Button {
                                cut = value
                            } label: {
                                VStack(spacing: 2) {
                                    Text(verbatim: "−\(Int(value * 100))%").font(.emi(.title2))
                                    Text(verbatim: "\(Int(estimate.weeklyBudget(cut: value))) kg").font(.caption).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, minHeight: 72)
                                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(cut == value ? Color.primary : .clear, lineWidth: 2.5)
                                }
                                .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(cut == value ? .isSelected : [])
                        }
                    }
                    .sensoryFeedback(.selection, trigger: cut)
                }
            },
            footer: {
                OnboardingPrimaryButton(title: "Next") {
                    weeklyBudgetKg = estimate.weeklyBudget(cut: cut)
                    onNext()
                }
            }
        )
    }
}

// MARK: - 6. First live trip

private struct OnboardingTripStep: View {
    let onNext: () -> Void
    @State private var tracker = TripTracker.shared

    var body: some View {
        OnboardingStepLayout(
            title: "trip.start.title",
            message: "trip.start.body",
            header: {
                OnboardingClaud(
                    score: 0.9,
                    message: String(localized: tracker.phase == .tracking ? "onboarding.trip.bubble.on" : "onboarding.trip.bubble"),
                    scale: 1.3
                )
            },
            content: {
                HStack(spacing: 24) {
                    ForEach(["figure.walk", "bicycle", "car.fill", "bus.fill", "tram.fill"], id: \.self) {
                        Image(systemName: $0).font(.title2)
                    }
                }
                .foregroundStyle(.green)
                .accessibilityHidden(true)
                if tracker.locationDenied {
                    Text("trip.denied").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
            },
            footer: {
                if tracker.phase == .tracking || tracker.locationDenied {
                    OnboardingPrimaryButton(title: "Next", action: onNext)
                } else {
                    OnboardingPrimaryButton(title: "trip.start") { tracker.start() }
                    OnboardingSecondaryButton(title: "Maybe Later", action: onNext)
                }
            }
        )
    }
}

// MARK: - 5. First activity

private struct OnboardingFirstLogStep: View {
    let onNext: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query private var activities: [Activity]

    private struct Quick: Identifiable {
        let type: ActivityEmissionType
        let quantity: Double
        let titleKey: String.LocalizationValue
        var id: ActivityEmissionType { type }
    }

    private let quicks: [Quick] = [
        Quick(type: .walking, quantity: 2, titleKey: "onboarding.log.walk"),
        Quick(type: .biking, quantity: 5, titleKey: "onboarding.log.bike"),
        Quick(type: .recycling, quantity: 1, titleKey: "onboarding.log.recycle"),
        Quick(type: .bus, quantity: 10, titleKey: "onboarding.log.bus"),
        Quick(type: .train, quantity: 20, titleKey: "onboarding.log.train"),
        Quick(type: .car, quantity: 10, titleKey: "onboarding.log.car"),
    ]

    @State private var selected: ActivityEmissionType? = nil
    @State private var loggedEmission: Double? = nil

    private func activity(for type: ActivityEmissionType) -> Activity? {
        activities.first { $0.type == type }
    }

    private func emission(for quick: Quick) -> Double {
        let factor = activity(for: quick.type)?.co2Emission
            ?? defaultActivities.first { $0.type == quick.type }?.co2Emission
            ?? 0
        return quick.quantity * factor
    }

    private func emissionText(_ value: Double) -> String {
        let amount = abs(value).formatted(.number.precision(.fractionLength(0...2)))
        return value < 0
            ? String(format: String(localized: "onboarding.log.saved"), amount)
            : String(format: String(localized: "onboarding.log.emitted"), amount)
    }

    private var score: Double {
        guard let loggedEmission else { return 0.6 }
        return loggedEmission < 0 ? 1 : 0.3
    }

    private var bubble: String {
        guard let loggedEmission else { return String(localized: "onboarding.log.bubble") }
        return loggedEmission < 0
            ? String(localized: "onboarding.log.bubble.green")
            : String(localized: "onboarding.log.bubble.emit")
    }

    var body: some View {
        OnboardingStepLayout(
            title: "onboarding.log.title",
            message: "onboarding.log.body",
            header: {
                OnboardingClaud(score: score, message: bubble, scale: 0.95)
            },
            content: {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(quicks) { quick in
                        quickCard(quick)
                    }
                }
                .allowsHitTesting(loggedEmission == nil)
            },
            footer: {
                if loggedEmission == nil {
                    OnboardingPrimaryButton(title: "onboarding.log.cta", isEnabled: selected != nil, action: logSelected)
                    OnboardingSecondaryButton(title: "Skip", action: onNext)
                } else {
                    OnboardingPrimaryButton(title: "Next", action: onNext)
                }
            }
        )
        .sensoryFeedback(.success, trigger: loggedEmission != nil)
    }

    private func quickCard(_ quick: Quick) -> some View {
        let isSelected = selected == quick.type
        let value = emission(for: quick)
        return Button {
            withAnimation(.spring(duration: 0.25)) { selected = quick.type }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top, spacing: 8) {
                    Text(verbatim: quick.type.emoji)
                        .font(.title3)
                    Text(verbatim: String(localized: quick.titleKey))
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(2, reservesSpace: true)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(verbatim: emissionText(value))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(value < 0 ? Color.green : Color.orange)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(isSelected ? Color.primary : .clear, lineWidth: 2.5)
            }
            .opacity(loggedEmission != nil && !isSelected ? 0.4 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
    }

    private func logSelected() {
        guard let type = selected, let quick = quicks.first(where: { $0.type == type }) else { return }
        let target: Activity
        if let existing = activity(for: type) {
            target = existing
        } else if let template = defaultActivities.first(where: { $0.type == type }) {
            target = Activity(
                type: template.type,
                name: template.type.defaultNameKey,
                activityDescription: template.activityDescription,
                quantityUnit: template.quantityUnit,
                emissionUnit: template.emissionUnit,
                co2Emission: template.co2Emission
            )
            modelContext.insert(target)
        } else {
            return
        }
        modelContext.insert(ActivityEvent(quantity: quick.quantity, activity: target))
        withAnimation(.spring(duration: 0.4, bounce: 0.3)) {
            loggedEmission = quick.quantity * target.co2Emission
        }
    }
}

// MARK: - 7. Streak, reminder and Apple Health

private struct OnboardingStreakStep: View {
    @Binding var isHealthConnected: Bool
    let onNext: () -> Void

    @State private var notificationManager = NotificationManager.shared
    @State private var healthTrigger = false

    private let healthStore = HKHealthStore()
    private let readTypes: Set<HKObjectType> = [
        HKQuantityType(.stepCount),
        HKQuantityType(.distanceWalkingRunning)
    ]

    var body: some View {
        OnboardingStepLayout(
            title: "onboarding.streak.title",
            message: "onboarding.streak.body",
            header: {
                OnboardingClaud(score: 0.9, message: String(localized: "onboarding.streak.bubble"), scale: 1.1)
            },
            content: {
                VStack(spacing: 10) {
                    permissionCard(
                        emoji: "🔔",
                        title: String(localized: "onboarding.streak.reminder.title"),
                        subtitle: String(localized: "onboarding.streak.reminder.body"),
                        isOn: notificationManager.isAuthorized
                    ) {
                        Task { await notificationManager.requestAuthorization() }
                    }

                    if HKHealthStore.isHealthDataAvailable() {
                        permissionCard(
                            emoji: "❤️",
                            title: String(localized: "onboarding.health.title"),
                            subtitle: String(localized: "onboarding.health.body"),
                            isOn: isHealthConnected
                        ) {
                            healthTrigger.toggle()
                        }
                    }
                }
            },
            footer: {
                OnboardingPrimaryButton(title: "Next", action: onNext)
            }
        )
        .healthDataAccessRequest(store: healthStore, readTypes: readTypes, trigger: healthTrigger) { result in
            Task { @MainActor in
                if case .success = result { isHealthConnected = true }
            }
        }
        .task { await notificationManager.checkAuthorization() }
    }

    private func permissionCard(emoji: String, title: String, subtitle: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        OnboardingOptionCard(
            emoji: emoji,
            title: title,
            subtitle: subtitle,
            isSelected: isOn,
            trailing: {
                if isOn {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.green)
                        .transition(.scale.combined(with: .opacity))
                } else {
                    Text("onboarding.permission.turnOn")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color(.systemBackground))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.accentColor, in: Capsule())
                }
            },
            action: {
                guard !isOn else { return }
                action()
            }
        )
        .animation(.spring(duration: 0.35), value: isOn)
    }
}

#Preview {
    OnboardingView()
        .environment(Store())
        .modelContainer(for: [Activity.self, ActivityEvent.self], inMemory: true)
}
