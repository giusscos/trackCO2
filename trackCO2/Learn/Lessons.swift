//
//  Lessons.swift
//  trackCO2
//

import SwiftUI

/// One-minute lessons, told by a character and picked from what the user logs.
struct Lesson: Identifiable, Hashable {
    let id: String
    let mascot: MascotType
    let triggers: [ActivityEmissionType]
    let source: EmissionSource?

    var title: String { NSLocalizedString("lesson." + id + ".title", comment: "") }
    var body: String { NSLocalizedString("lesson." + id + ".body", comment: "") }

    static let all: [Lesson] = [
        Lesson(id: "share", mascot: .claud, triggers: [.car, .motorcycle], source: .travel),
        Lesson(id: "beef", mascot: .tri, triggers: [.beef, .chicken], source: .food),
        Lesson(id: "flight", mascot: .ert, triggers: [.airplane], source: .travel),
        Lesson(id: "grid", mascot: .ert, triggers: [.electricity, .solarEnergy], source: .electricity),
        Lesson(id: "heat", mascot: .claud, triggers: [.naturalGas], source: nil),
        Lesson(id: "walk", mascot: .claud, triggers: [.walking, .biking], source: nil),
        Lesson(id: "train", mascot: .ert, triggers: [.train, .bus], source: .travel),
        Lesson(id: "cheese", mascot: .tri, triggers: [.dairy, .vegetables, .rice], source: .food),
        Lesson(id: "stream", mascot: .claud, triggers: [.streaming, .clothing, .recycling], source: .streaming),
        Lesson(id: "trees", mascot: .tri, triggers: [.treePlanting], source: nil),
    ]

    /// The first unread lesson that matches recent entries, newest entry first; then any unread one; then the oldest read.
    static func next(recentTypes: [ActivityEmissionType], read: [String]) -> Lesson {
        let unread = all.filter { !read.contains($0.id) }
        for type in recentTypes {
            if let match = unread.first(where: { $0.triggers.contains(type) }) { return match }
        }
        return unread.first ?? all.first { $0.id == read.first } ?? all[0]
    }
}

/// Any of the three characters, drawn at a given width.
struct MascotFace: View {
    let mascot: MascotType
    var width: CGFloat = 60

    var body: some View {
        Group {
            switch mascot {
            case .claud: ClaudCloudView(color: ClaudHealth(score: 0.9).cloudBodyColor, baseEyeOpenness: 1, isHungry: false)
            case .tri: TriTreeView(baseEyeOpenness: 1, isHungry: false)
            case .ert: ErtEarthView(baseEyeOpenness: 1, isHungry: false)
            }
        }
        .fixedSize()
        .scaleEffect(width / 140)
        .frame(width: width, height: width)
        .accessibilityHidden(true)
    }
}
