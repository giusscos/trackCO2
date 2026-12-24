//
//  trackCO2App.swift
//  trackCO2
//
//  Created by Giuseppe Cosenza on 29/06/25.
//

import SwiftUI
import SwiftData
import TipKit
import UserNotifications

/// iOS can start the app in the background for a drive, without any window, so tracking is set up here.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // Set here and not in the App initializer: that is too early and drops the app's accent colour.
        // Large titles in the same rounded, heavy type as the numbers. They still follow the text size setting.
        let title = UIFont.preferredFont(forTextStyle: .largeTitle)
        let heavy = UIFont.systemFont(ofSize: title.pointSize, weight: .heavy)
        if let rounded = heavy.fontDescriptor.withDesign(.rounded) {
            UINavigationBar.appearance().largeTitleTextAttributes = [.font: UIFont(descriptor: rounded, size: 0)]
        }
        EmissionUpdater.run(in: AppDatabase.container.mainContext)
        _ = TripTracker.shared
        return true
    }
}

@main
struct trackCO2App: App {
    @UIApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @State private var store = Store()

    private let sharedModelContainer = AppDatabase.container

    init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-screenshotData") { Tips.hideAllTipsForTesting() }
        #endif
        do {
            try Tips.configure([
                .datastoreLocation(.applicationDefault),
                .displayFrequency(.immediate)
            ])
        } catch {
            print("Error initializing TipKit \(error.localizedDescription)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                    Task { await NotificationManager.shared.checkAuthorization() }
                }
        }
        .modelContainer(sharedModelContainer)
    }
}
