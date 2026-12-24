//
//  BudgetView.swift
//  trackCO2
//

import SwiftData
import SwiftUI

struct BudgetView: View {
    @AppStorage("weeklyBudgetKg") private var weeklyBudgetKg: Double = 115.0
    @Query var activities: [Activity]

    var weeklyConsumption: Double { calculateWeeklyEmitted(activities: activities) }

    var progress: Double {
        weeklyBudgetKg > 0 ? min(weeklyConsumption / weeklyBudgetKg, 1.0) : 0
    }

    var isOverBudget: Bool { weeklyConsumption > weeklyBudgetKg }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            NavigationLink {
                BudgetSettingsView()
            } label: {
                CardHeader(title: "Budget")
            }
            .buttonStyle(.plain)

            BigNumber(
                weeklyConsumption.formatted(.number.precision(.fractionLength(0))),
                unit: "/ \(weeklyBudgetKg.formatted(.number.precision(.fractionLength(0)))) kg",
                color: isOverBudget ? .red : .primary
            )
            ThickBar(progress: progress, color: isOverBudget ? .red : .green)
        }
        .homeCard()
    }
}

// MARK: - Settings

private struct BudgetPreset: Identifiable {
    let id = UUID()
    let label: String
    let value: Double
}

struct BudgetSettingsView: View {
    @AppStorage("weeklyBudgetKg") private var weeklyBudgetKg: Double = 115.0
    @State private var draft: Double = 115.0

    private var presets: [BudgetPreset] {
        let estimate = FootprintEstimate(profile: .current)
        return [
            BudgetPreset(label: String(localized: "budget.cut10"), value: estimate.weeklyBudget(cut: 0.1)),
            BudgetPreset(label: String(localized: "budget.cut20"), value: estimate.weeklyBudget(cut: 0.2)),
            BudgetPreset(label: String(localized: "budget.cut30"), value: estimate.weeklyBudget(cut: 0.3)),
        ]
    }

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Weekly limit").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        TextField("kg", value: $draft, format: .number.precision(.fractionLength(0...1)))
                            .keyboardType(.decimalPad)
                            .font(.system(size: 60, weight: .heavy, design: .rounded))
                            .fixedSize()
                        Text("kg CO₂").font(.emi(.title3))
                    }
                }
            } header: {
                Text("CO₂ Budget")
            } footer: {
                Text("budget.footer")
            }

            Section("Presets") {
                ForEach(presets) { preset in
                    Button {
                        withAnimation { draft = preset.value }
                    } label: {
                        HStack {
                            Text(preset.label)
                            Spacer()
                            Text("\(Int(preset.value)) kg").font(.emi(.headline))
                            if draft == preset.value {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                    }
                    .foregroundStyle(.primary)
                }
            }
        }
        .navigationTitle("CO₂ Budget")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { draft = weeklyBudgetKg }
        .onChange(of: draft) { _, v in weeklyBudgetKg = v }
    }
}

#Preview {
    NavigationStack { BudgetView() }
}
