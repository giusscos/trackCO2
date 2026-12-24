//
//  AppDatabase.swift
//  trackCO2
//

import SwiftData

/// The one database, shared by the app and its App Intents.
enum AppDatabase {
    static let container: ModelContainer = {
        let schema = Schema([
            Activity.self,
            FavoritePlace.self,
        ])
        // Without `.none`, SwiftData would move to the widget's App Group and existing users would see an empty app.
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false, groupContainer: .none)
        // To enable iCloud sync, replace the line above with:
        //   ModelConfiguration(schema: schema, isStoredInMemoryOnly: false, groupContainer: .none, cloudKitDatabase: .automatic)
        // and add the iCloud + CloudKit entitlements in Xcode → Signing & Capabilities.

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()
}
