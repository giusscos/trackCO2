//
//  SummaryView.swift
//  trackCO2
//
//  Created by Giuseppe Cosenza on 06/07/25.
//

import SwiftData
import SwiftUI
import HealthKit
import StoreKit

struct SummaryView: View {
    enum ActiveSheet: Identifiable {
        case createActivityEvent
        case createActivity
        case selectActivities
        case selectAppIcon
        case customizeHomeOrder
        case paywall

        var id: String {
            switch self {
            case .createActivityEvent: return "createActivityEvent"
            case .createActivity:      return "createActivity"
            case .selectActivities:    return "selectActivities"
            case .selectAppIcon:       return "selectAppIcon"
            case .customizeHomeOrder:  return "customizeHomeOrder"
            case .paywall:             return "paywall"
            }
        }
    }

    private static let widgetColumns = [
        GridItem(.flexible(minimum: 0), spacing: 10),
        GridItem(.flexible(minimum: 0), spacing: 10)
    ]

    /// Changes when a `claud://log` link arrives; opens the log-activity sheet.
    var logRequestID: Int = 0

    @AppStorage("appIcon") var appIcon: String = defaultAppIcon
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage("skippedHealthInOnboarding") private var skippedHealthInOnboarding = false
    @AppStorage("weeklyBudgetKg") private var weeklyBudgetKg: Double = 115
    @AppStorage("homeSectionOrder") private var homeSectionOrderRaw: String = HomeSection.defaultOrderRaw

    @Environment(\.modelContext) var modelContext
    @Environment(\.requestReview) var requestReview
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @Query var activities: [Activity]

    @State private var healthKitManager = HealthKitManager.shared
    @State private var notificationManager = NotificationManager.shared

    @State var activeSheet: ActiveSheet?

    @State private var manageSubscription: Bool = false

    @Environment(Store.self) private var storeKit

    @State private var showAddYesterdayWalkingAlert = false
    @State private var yesterdayDistance: Double = 0.0
    @State private var healthKitAuthorized: Bool = false
    @State private var reviewCheckTask: Task<Void, Never>?

    @State private var shareImage: UIImage?
    @State private var showShareSheet = false
    @State private var entryCount = 0

    @AppStorage(StepCommitment.storageKey) private var stepCommitment = Data()

    #if DEBUG
    @State private var showEraseAllDataConfirmation = false
    @State private var didGenerateScreenshotData = false
    #endif

    /// People with a streak have seen the value, so the offer moves to the top.
    private var showsBannerEarly: Bool { calculateCurrentStreak(activities: activities) >= 3 }

    /// Changes whenever something the widget shows may have changed.
    private var widgetKey: [Double] {
        [
            calculateWeeklyEmitted(activities: activities), weeklyBudgetKg,
            Double(activities.reduce(0) { $0 + ($1.events?.count ?? 0) }), Double(stepCommitment.hashValue)
        ]
    }

    private var sectionOrder: [HomeSection] {
        HomeSection.resolvedOrder(from: homeSectionOrderRaw)
    }

    var body: some View {
        NavigationStack {
            summaryScrollContent
                .navigationTitle("Summary")
                .toolbar { summaryToolbar() }
                .sheet(item: $activeSheet, content: sheetContent)
                .sheet(isPresented: $showShareSheet) { shareSheet }
                .manageSubscriptionsSheet(isPresented: $manageSubscription, subscriptionGroupID: storeKit.groupId)
                .onAppear(perform: handleAppear)
                .onChange(of: widgetKey, initial: true) { _, _ in WidgetBridge.refresh(activities: activities) }
                .onChange(of: logRequestID) { _, _ in
                    activeSheet = .createActivityEvent
                }
                .onChange(of: hasCompletedOnboarding, handleOnboardingChange)
                .onChange(of: activeSheet, handleActiveSheetChange)
                .onDisappear { reviewCheckTask?.cancel() }
                .modifier(SummaryDebugDialogModifier(
                    showEraseAllDataConfirmation: debugEraseBinding,
                    onErase: eraseAllDataIfDebug
                ))
                .alert(
                    "Add yesterday's walking distance?",
                    isPresented: $showAddYesterdayWalkingAlert,
                    actions: walkingAlertActions,
                    message: walkingAlertMessage
                )
        }
    }

    // MARK: - Subviews

    private var summaryScrollContent: some View {
        ScrollView {
            VStack(spacing: 10) {
                if !storeKit.hasPaid, showsBannerEarly {
                    ClaudPlusBannerView()
                }

                if horizontalSizeClass == .regular {
                    // Two columns on regular width (iPhone Duo inner display, iPad),
                    // alternating sections so the user's order still reads left to right.
                    HStack(alignment: .top, spacing: 10) {
                        sectionColumn(sectionOrder.enumerated().filter { $0.offset.isMultiple(of: 2) }.map(\.element))
                        sectionColumn(sectionOrder.enumerated().filter { !$0.offset.isMultiple(of: 2) }.map(\.element))
                    }
                } else {
                    ForEach(sectionOrder) { section in
                        sectionView(section)
                    }
                }

                if !storeKit.hasPaid, !showsBannerEarly {
                    ClaudPlusBannerView()
                }

                HStack(spacing: 16) {
                    Link("Terms of Service", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                    Link("Privacy Policy", destination: URL(string: "https://giusscos.com/work/claud/privacy/")!)
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.vertical, 12)

                #if DEBUG
                HStack {
                    Button("Add mock data", systemImage: "wand.and.stars", action: generateMockData)
                    Button("Full reset", systemImage: "trash", role: .destructive) { showEraseAllDataConfirmation = true }
                }
                .buttonStyle(.bordered)
                .padding(.top)
                #endif
            }
            .padding()
            .frame(minWidth: 0, maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
    }

    @ViewBuilder
    private func sectionView(_ section: HomeSection) -> some View {
        switch section {
        case .mascot:
            ClaudMascotView(
                healthScore: calculateWeeklyCO2Health(activities: activities),
                week: WidgetBridge.week(activities: activities)
            )
        case .learn:
            BestStepCard()
            LessonCard()
        case .footprint:
            FootprintCard()
        case .co2Chart:
            CO2ChartView()
        case .weather:
            WeatherSuggestionView()
        case .healthKit:
            if healthKitAuthorized {
                pairedWidgets {
                    StepCountView()
                    WalkingRunningDistanceView()
                }
            }
        case .balance:
            pairedWidgets {
                CompensationView()
                ConsumptionView()
            }
        case .budgetStreak:
            pairedWidgets {
                BudgetView()
                StreakView()
            }
        case .insights:
            pairedWidgets {
                MostUsedView()
                TipsView()
            }
        case .trends:
            if hasAnyTrendsData(activities: activities) {
                TrendsView()
            }
        case .calendar:
            NavigationLink {
                PremiumGate(feature: .calendar) {
                    CalendarHeatmapView()
                }
            } label: {
                CalendarHeatmapPreviewRow(activities: activities)
            }
            .buttonStyle(.plain)
        }
    }

    private func sectionColumn(_ sections: [HomeSection]) -> some View {
        VStack(spacing: 10) {
            ForEach(sections) { section in
                sectionView(section)
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .top)
        // Cards keep their own height instead of stretching to match the longer column.
        .fixedSize(horizontal: false, vertical: true)
    }

    private func pairedWidgets<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        LazyVGrid(columns: Self.widgetColumns, alignment: .leading, spacing: 10) {
            content()
        }
        .frame(minWidth: 0, maxWidth: .infinity)
    }

    @ToolbarContentBuilder
    private func summaryToolbar() -> some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                activeSheet = .createActivityEvent
            } label: {
                if #available(iOS 26, *) {
                    Label("Add", systemImage: "plus")
                } else {
                    Label("Add", systemImage: "plus.circle.fill")
                }
            }
            .disabled(activities.isEmpty)
        }

        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                moreMenuContent
            } label: {
                if #available(iOS 26, *) {
                    Label("More", systemImage: "ellipsis")
                } else {
                    Label("More", systemImage: "ellipsis.circle.fill")
                }
            }
        }
    }

    @ViewBuilder
    private var moreMenuContent: some View {
        Button {
            activeSheet = .createActivity
        } label: {
            Label("Add activity", systemImage: "plus")
        }

        Button {
            activeSheet = .selectActivities
        } label: {
            Label("Add default activities", systemImage: "square.and.arrow.down.on.square")
        }

        Divider()

        Button {
            generateAndShare()
        } label: {
            Label("Share my stats", systemImage: "square.and.arrow.up")
        }
        .disabled(activities.isEmpty)

        Button {
            activeSheet = .customizeHomeOrder
        } label: {
            Label("Customize Home", systemImage: "arrow.up.arrow.down")
        }

        Divider()

        Button {
            activeSheet = .selectAppIcon
        } label: {
            Label("App Icon", systemImage: "inset.filled.square.dashed")
        }

        Divider()

        if notificationManager.isAuthorized {
            Button(role: .destructive) {
                notificationManager.cancelReminders()
            } label: {
                Label("Turn off reminders", systemImage: "bell.slash")
            }
        } else {
            Button {
                Task { await notificationManager.requestAuthorization() }
            } label: {
                Label("Enable daily reminder", systemImage: "bell.badge")
            }
        }

        if skippedHealthInOnboarding {
            Button {
                skippedHealthInOnboarding = false
                loadHealthKitData()
            } label: {
                Label("health.menu.connect", systemImage: "heart")
            }
        }

        Divider()

        if !storeKit.hasPaid {
            Button {
                activeSheet = .paywall
            } label: {
                Label("premium.menu.upgrade", systemImage: "sparkles")
            }
        }

        if storeKit.purchasedSubscriptions.count > 0 {
            Button {
                manageSubscription.toggle()
            } label: {
                Text("Manage subscription")
            }
        }

        #if DEBUG
        Divider()

        Button {
            generateMockData()
        } label: {
            Label("Add mock data", systemImage: "wand.and.stars")
        }

        Button(role: .destructive) {
            showEraseAllDataConfirmation = true
        } label: {
            Label("Full reset", systemImage: "trash")
        }
        #endif
    }

    @ViewBuilder
    private func sheetContent(_ sheet: ActiveSheet) -> some View {
        switch sheet {
        case .createActivityEvent:
            ListActivityEventView()
        case .createActivity:
            PremiumGate(feature: .customActivities, presentation: .modal) {
                CreateActivityView()
            }
        case .selectActivities:
            SelectActivitiesToPersistView()
        case .selectAppIcon:
            PremiumGate(feature: .appIcons, presentation: .modal) {
                SelectAppIconView(selectedIcon: $appIcon)
            }
        case .customizeHomeOrder:
            PremiumGate(feature: .customizeHome, presentation: .modal) {
                CustomizeHomeOrderView(orderRaw: $homeSectionOrderRaw)
            }
        case .paywall:
            PaywallView(
                onPurchaseComplete: { activeSheet = nil },
                onClose: { activeSheet = nil }
            )
        }
    }

    @ViewBuilder
    private var shareSheet: some View {
        if let img = shareImage {
            ShareSheet(items: [img])
                .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private func walkingAlertActions() -> some View {
        Button("Add", role: .none, action: addYesterdayWalking)
        Button("Cancel", role: .cancel) {}
    }

    private func walkingAlertMessage() -> Text {
        Text("You walked \(String(format: "%.2f", yesterdayDistance / 1000.0)) km yesterday. Would you like to record this as an activity event?")
    }

    // MARK: - Lifecycle

    private func handleAppear() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-screenshotData"), !didGenerateScreenshotData {
            didGenerateScreenshotData = true
            try? DevelopmentDataManager.generateScreenshotData(in: modelContext)
        }
        #endif
        guard hasCompletedOnboarding else { return }
        loadHealthKitData()
        checkMilestones()
    }

    private func handleOnboardingChange(_: Bool, completed: Bool) {
        guard completed else { return }
        loadHealthKitData()
    }

    private func handleActiveSheetChange(_ previous: ActiveSheet?, sheet: ActiveSheet?) {
        let count = activities.reduce(0) { $0 + ($1.events?.count ?? 0) }
        if sheet == .createActivityEvent { entryCount = count }
        // Ask only after something was really logged.
        guard sheet == nil, previous == .createActivityEvent, count > entryCount else { return }
        scheduleReviewRequestIfAppropriate()
    }

    // MARK: - Actions

    @MainActor
    private func generateAndShare() {
        let card = ShareCardView(activities: activities)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: card)
        renderer.scale = UIScreen.main.scale
        guard let uiImage = renderer.uiImage else { return }
        shareImage = uiImage
        showShareSheet = true
    }

    private func checkMilestones() {
        guard notificationManager.isAuthorized else { return }
        let compensation = calculateCO2Totals(activities: activities).compensation
        let milestones: [Double] = [10, 50, 100, 250, 500, 1000]
        if let milestone = milestones.last(where: { compensation >= $0 }) {
            notificationManager.sendMilestoneNotification(offsetKg: milestone)
        }
    }

    private func addYesterdayWalking() {
        let walkingActivity = activities.first { $0.type == .walking }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
              let walkingActivity else { return }
        let event = ActivityEvent(quantity: yesterdayDistance / 1000.0, activity: walkingActivity)
        event.createdAt = yesterday
        modelContext.insert(event)
    }

    private func loadHealthKitData() {
        // Don't re-prompt people who skipped Health in onboarding; they can connect from the menu.
        guard !skippedHealthInOnboarding else { return }
        healthKitManager.requestAuthorization { success in
            healthKitAuthorized = success
            if success {
                healthKitManager.fetchTodayData()
                healthKitManager.fetchHistoryData()
                healthKitManager.fetchStepsPerHourForToday()
                healthKitManager.fetchDistancePerHourForToday()
                healthKitManager.fetchYesterdayDistance { distance in
                    guard distance > 0 else { return }
                    let walkingActivity = activities.first { $0.type == .walking }
                    let calendar = Calendar.current
                    let today = calendar.startOfDay(for: Date())
                    guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return }
                    let hasEvent = walkingActivity?.events?.contains(where: { event in
                        calendar.isDate(event.createdAt, inSameDayAs: yesterday)
                    }) ?? false
                    if !hasEvent {
                        yesterdayDistance = distance
                        showAddYesterdayWalkingAlert = true
                    }
                }
            }
        }
    }

    #if DEBUG
    private var debugEraseBinding: Binding<Bool> {
        $showEraseAllDataConfirmation
    }

    private func eraseAllDataIfDebug() {
        eraseAllData()
    }

    private func generateMockData() {
        do {
            try DevelopmentDataManager.generateMockData(in: modelContext)
        } catch {
            print("Failed to generate mock data: \(error.localizedDescription)")
        }
    }

    private func eraseAllData() {
        do {
            try DevelopmentDataManager.fullReset(in: modelContext)
        } catch {
            print("Failed to erase data: \(error.localizedDescription)")
        }
    }
    #else
    private var debugEraseBinding: Binding<Bool> {
        .constant(false)
    }

    private func eraseAllDataIfDebug() {}
    #endif

    private func scheduleReviewRequestIfAppropriate() {
        reviewCheckTask?.cancel()
        reviewCheckTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(AppReviewManager.promptDelay))
            guard !Task.isCancelled else { return }
            guard activeSheet == nil, !showAddYesterdayWalkingAlert else { return }
            guard AppReviewManager.shouldRequestReview(activities: activities) else { return }
            requestReview()
            AppReviewManager.markReviewRequested()
        }
    }
}

// MARK: - Debug Dialog

private struct SummaryDebugDialogModifier: ViewModifier {
    @Binding var showEraseAllDataConfirmation: Bool
    let onErase: () -> Void

    func body(content: Content) -> some View {
        #if DEBUG
        content
            .confirmationDialog(
                "Reset everything?",
                isPresented: $showEraseAllDataConfirmation,
                titleVisibility: .visible
            ) {
                Button("Full reset", role: .destructive, action: onErase)
            } message: {
                Text("Deletes all entries, trips, places and settings, then shows onboarding again.")
            }
        #else
        content
        #endif
    }
}

// MARK: - Calendar Preview Row

private struct CalendarHeatmapPreviewRow: View {
    let activities: [Activity]

    private let calendar = Calendar.current

    private var last14Days: [Date] {
        (0..<14).compactMap { calendar.date(byAdding: .day, value: -$0, to: Date()) }.reversed()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CardHeader(title: "Activity Calendar")

            let days = dailyEmissions(activities: activities)
            HStack(spacing: 4) {
                ForEach(last14Days, id: \.self) { date in
                    let net = days[calendar.startOfDay(for: date)]
                    let style = CO2DayStyle.style(for: net)
                    ZStack {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(style.color)
                        if let glyph = style.glyph, net != nil {
                            Text(glyph)
                                .font(.system(size: 10))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 30)
                    .overlay {
                        if calendar.isDateInToday(date) {
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(Color.accentColor, lineWidth: 2)
                        }
                    }
                    .accessibilityLabel(style.accessibilityLabel)
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity)
        }
        .homeCard()
    }
}

#Preview {
    SummaryView()
        .environment(Store())
}
