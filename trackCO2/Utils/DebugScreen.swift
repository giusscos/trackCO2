//
//  DebugScreen.swift
//  trackCO2
//

#if DEBUG
import SwiftData
import SwiftUI
import WidgetKit

/// Opens one screen directly, for screenshots and layout checks: `-screen footprint [-screenshotData]`.
struct DebugScreen: View {
    let name: String
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ActivityEvent.createdAt, order: .reverse) private var events: [ActivityEvent]
    @Query private var activities: [Activity]
    @State private var ready = false

    var body: some View {
        Group {
            if ready { screen } else { Color(.systemBackground) }
        }
        .onAppear {
            guard !ready else { return }
            if ProcessInfo.processInfo.arguments.contains("-screenshotData") {
                try? DevelopmentDataManager.generateScreenshotData(in: modelContext)
            }
            if name == "tracking" { TripTracker.shared.showDemo(.tracking) }
            if name == "review" { TripTracker.shared.showDemo(.review) }
            ready = true
        }
    }

    @ViewBuilder private var screen: some View {
        switch name {
        case "trips", "tracking", "review": tabs(.trips)
        case "footprint": NavigationStack { FootprintView() }
        case "report": NavigationStack { ReportView() }
        case "paywall": PaywallView()
        case "log": ListActivityEventView()
        case "whatsnew": WhatsNewView()
        case "review-invite": Color.clear.sheet(isPresented: .constant(true)) { ReviewInviteView() }
        case "tips": NavigationStack { ListTipsView() }
        case "emitted": NavigationStack { EntriesView(kind: .emitted) }
        case "all": NavigationStack { EntriesView(kind: .all) }
        case "trends": NavigationStack { ListTrendsView() }
        case "widgets": WidgetGallery(activities: activities)
        case "calendar": NavigationStack { CalendarHeatmapView() }
        case "budget": NavigationStack { BudgetSettingsView() }
        case "mostused": NavigationStack { ListMostUsedView() }
        case "forecast": NavigationStack { ListWeatherForecastView() }
        case "activities": ListActivityView()
        case "create": CreateActivityView()
        case "order": CustomizeHomeOrderView(orderRaw: .constant(HomeSection.defaultOrderRaw))
        case "icon": SelectAppIconView(selectedIcon: .constant("claud"))
        case "share": ShareCardView(activities: activities)
        case "locked": NavigationStack { PremiumLockedView(feature: .trends) }
        case "planner": NavigationStack { TripsView() }
        case "add": SelectActivitiesToPersistView()
        case "onboarding": OnboardingView()
        case "beef": entry(.beef)
        case "learn":
            ScrollView {
                VStack(spacing: 8) { BestStepCard(); LessonCard() }.padding()
            }
        default: tabs(.home)
        }
    }

    /// The same tabs as the app, so captures look like the real thing.
    private func tabs(_ tab: AppTab) -> some View {
        TabView(selection: .constant(tab)) {
            SummaryView().tabItem { Label("Home", systemImage: "house.fill") }.tag(AppTab.home)
            LiveTripsView().tabItem { Label("Trips", systemImage: "map.fill") }.tag(AppTab.trips)
            ListActivityView().tabItem { Label("Activities", systemImage: "list.bullet") }.tag(AppTab.activities)
        }
        .tabViewStyle(.sidebarAdaptable)
    }

    @ViewBuilder private func entry(_ type: ActivityEmissionType) -> some View {
        if let event = events.first(where: { $0.activity?.type == type }) {
            NavigationStack { EntryDetailView(event: event) }
        }
    }
}

/// Every widget size at its real iPhone dimensions, with the current entries.
private struct WidgetGallery: View {
    let activities: [Activity]

    var body: some View {
        let snapshot = WidgetBridge.snapshot(activities: activities)
        let tomorrow = Date.now.addingTimeInterval(86_400)
        ScrollView {
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    tile(.systemSmall, WidgetWeek(snapshot, on: .now), 170, 170)
                    tile(.systemSmall, WidgetWeek(over(snapshot), on: tomorrow), 170, 170)
                }
                tile(.systemMedium, WidgetWeek(snapshot, on: .now), 364, 170)
                tile(.systemLarge, WidgetWeek(snapshot, on: .now), 364, 382)
            }
            .padding(.top, 60)
        }
        .frame(maxWidth: .infinity)
        .background(Color.gray.opacity(0.35))
        .ignoresSafeArea()
    }

    private func over(_ snapshot: WidgetSnapshot) -> WidgetSnapshot {
        var copy = snapshot
        copy.budgetKg = 40
        return copy
    }

    private func tile(_ family: WidgetFamily, _ week: WidgetWeek, _ width: CGFloat, _ height: CGFloat) -> some View {
        WeekWidgetView(family: family, week: week)
            .padding(16)
            .frame(width: width, height: height)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}
#endif
