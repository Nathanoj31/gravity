import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Karte eines Plans: nächster fälliger Tag mit Start-Button, Mesozyklus-Woche, Tage zum Bearbeiten (PL-02, PL-03).
struct PlanCard: View {
    let plan: Plan
    let nextDay: PlanDay?
    let canStart: Bool
    let onStart: @MainActor (PlanDay) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            NavigationLink(value: PlanRoute.plan(plan.id)) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(plan.name)
                            .font(.headline)
                            .foregroundStyle(GravityColor.textPrimary)
                        Text(subtitle)
                            .font(.footnote)
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(GravityColor.textTertiary)
                }
            }
            .buttonStyle(.plain)

            if let nextDay {
                Button {
                    onStart(nextDay)
                } label: {
                    Label("\(nextDay.name) starten", systemImage: "play.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .disabled(!canStart || nextDay.orderedExercises.isEmpty)
            }
        }
        .padding(GravitySpacing.medium)
        .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
    }

    private var subtitle: String {
        var parts = [plan.orderedDays.map(\.name).joined(separator: " · ")]
        if let mesocycle = plan.activeMesocycle, let index = mesocycle.weekIndex(at: .now) {
            let week = mesocycle.orderedWeeks[index]
            parts.append(week.isDeload
                ? String(localized: "Deload-Woche")
                : String(localized: "Woche \(index + 1) von \(mesocycle.orderedWeeks.count)"))
        }
        if let nextDay {
            parts.append(String(localized: "Als Nächstes: \(nextDay.name)"))
        }
        return parts.filter { !$0.isEmpty }.joined(separator: "\n")
    }
}

/// Eine Vorlage mit Start und Löschen (PL-04).
struct TemplateRow: View {
    let template: WorkoutTemplate
    let canStart: Bool
    let onStart: @MainActor () -> Void
    let onDelete: @MainActor () -> Void
    @State private var isConfirmingDelete = false

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            VStack(alignment: .leading, spacing: 2) {
                Text(template.name)
                    .font(.headline)
                Text(template.orderedExercises.compactMap { $0.exercise?.name }.joined(separator: ", "))
                    .font(.footnote)
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(2)
            }
            Spacer()
            Button("Starten", systemImage: "play.fill", action: onStart)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.circle)
                .disabled(!canStart)
        }
        .padding(GravitySpacing.medium)
        .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        .contextMenu {
            Button("Vorlage löschen", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
        }
        .confirmationDialog("Vorlage löschen?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive, action: onDelete)
        }
    }
}

/// Neuen Plan anlegen: Name und Trainingstage, mit Vorlagen für gängige Splits (PL-01, PL-02).
struct NewPlanSheet: View {
    let repository: any PlanRepository
    let onCreated: @MainActor (Plan) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var days = "Push, Pull, Beine"
    @State private var errorMessage: String?

    /// Gängige Splits als Startpunkt.
    private static let presets: [(name: String, days: String)] = [
        ("Push/Pull/Beine", "Push, Pull, Beine"),
        ("Oberkörper/Unterkörper", "Oberkörper, Unterkörper"),
        ("Ganzkörper", "Ganzkörper A, Ganzkörper B"),
        ("Arnold-Split", "Brust & Rücken, Schultern & Arme, Beine"),
        ("Einzelner Tag", "Training"),
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name, z. B. PPL", text: $name)
                }
                Section {
                    ScrollView(.horizontal) {
                        HStack(spacing: GravitySpacing.xSmall) {
                            ForEach(Self.presets, id: \.name) { preset in
                                ChipButton(
                                    preset.name,
                                    systemImage: days == preset.days ? "checkmark" : "rectangle.stack",
                                    color: days == preset.days ? GravityColor.accent : GravityColor.textPrimary
                                ) {
                                    days = preset.days
                                    if name.isEmpty { name = preset.name }
                                }
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                    TextField("Trainingstage", text: $days, axis: .vertical)
                } header: {
                    Text("Trainingstage")
                } footer: {
                    Text("Mit Komma trennen. Die Reihenfolge ist die Abfolge im Split; Übungen fügst du danach je Tag hinzu.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(GravityColor.background)
            .navigationTitle("Neuer Plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Anlegen", action: create)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .errorAlert($errorMessage)
        }
        .presentationDetents([.medium, .large])
        .gravityTheme()
    }

    private func create() {
        let dayNames = days.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        do {
            let plan = try repository.createPlan(name: name, dayNames: dayNames.isEmpty ? ["Tag A"] : dayNames)
            dismiss()
            onCreated(plan)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Mesozyklus eines Plans als Panel (PL-03): Wochen, Steigerung je Woche, Deload am Ende.
struct MesocyclePanel: View {
    let plan: Plan
    let repository: any PlanRepository
    @Binding var errorMessage: String?
    let onUpdate: @MainActor () -> Void

    @State private var weeks = 5
    @State private var increase = 2.5
    @State private var deload = true

    var body: some View {
        if let mesocycle = plan.activeMesocycle {
            running(mesocycle)
        } else {
            GravityPanel(
                "Mesozyklus",
                footer: String(localized: "Ein Block über mehrere Wochen. In der Deload-Woche trainierst du leichter; Gravity weist dich darauf hin.")
            ) {
                Stepper("Wochen: \(weeks)", value: $weeks, in: 2...12)
                Stepper("Steigerung je Woche: \(GravityFormat.number(increase)) %", value: $increase, in: 0...10, step: 0.5)
                Toggle("Letzte Woche als Deload", isOn: $deload)
                Button("Mesozyklus ab heute starten", systemImage: "calendar.badge.plus") {
                    run {
                        try repository.startMesocycle(
                            for: plan,
                            weeks: weeks,
                            weeklyIncreasePercent: increase,
                            deloadLastWeek: deload,
                            start: .now
                        )
                    }
                }
                .font(.body.weight(.semibold))
            }
        }
    }

    private func running(_ mesocycle: Mesocycle) -> some View {
        let index = mesocycle.weekIndex(at: .now)
        let count = mesocycle.orderedWeeks.count
        let current: String = if let index, mesocycle.orderedWeeks[index].isDeload {
            String(localized: "Deload (\(index + 1)/\(count))")
        } else if let index {
            String(localized: "\(index + 1) von \(count)")
        } else {
            String(localized: "Abgeschlossen")
        }
        let percent = index.flatMap { mesocycle.plannedIncreasePercent(inWeek: $0) } ?? 0
        return GravityPanel("Mesozyklus") {
            PanelRow("Gestartet", value: GravityFormat.day(mesocycle.startDate), systemImage: "calendar", color: GravityColor.strength)
            PanelRow("Aktuelle Woche", value: current, systemImage: "chart.bar.fill", color: GravityColor.strength)
            if percent > 0 {
                PanelRow(
                    "Geplante Steigerung",
                    value: "+\(GravityFormat.number(percent)) %",
                    systemImage: "arrow.up.right",
                    color: GravityColor.positive
                )
            }
            Button("Mesozyklus beenden", role: .destructive) {
                run { try repository.end(mesocycle) }
            }
        }
    }

    private func run(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
        }
        onUpdate()
    }
}
