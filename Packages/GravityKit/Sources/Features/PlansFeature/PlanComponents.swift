import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Ein Plan im Training-Tab: Tage, nächster Tag, letztes Training und Fortschritt im
/// Mesozyklus. Tippen öffnet den Plan; Bearbeiten, Duplizieren und Löschen liegen im „…“-Menü
/// und im Kontextmenü. Gestartet wird über die Karte „Als Nächstes“ oben, damit es nur einen
/// Start-Knopf gibt (PL-02, PL-03).
struct PlanRow: View {
    let plan: Plan
    let nextDay: PlanDay?
    let onOpen: @MainActor () -> Void
    let onDuplicate: @MainActor () -> Void
    let onDelete: @MainActor () -> Void
    var now = Date.now

    var body: some View {
        HStack(alignment: .top, spacing: GravitySpacing.small) {
            Button(action: onOpen) {
                content.contentShape(.rect)
            }
            .buttonStyle(.plain)

            Menu {
                actions
            } label: {
                RoundIconLabel(systemImage: "ellipsis")
            }
            .accessibilityLabel("Aktionen für \(plan.name)")
        }
        .contextMenu { actions }
    }

    private var content: some View {
        HStack(alignment: .top, spacing: GravitySpacing.small) {
            PanelIcon(systemImage: "list.bullet.rectangle.fill", tint: GravityColor.strength, size: 40)
            VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
                Text(plan.name)
                    .font(.headline)
                    .foregroundStyle(GravityColor.textPrimary)
                Text(plan.dayList)
                    .font(.footnote)
                    .foregroundStyle(GravityColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 2) {
                    if let nextDay, plan.orderedDays.count > 1 {
                        detail(String(localized: "Als Nächstes: \(nextDay.name)"), systemImage: "arrow.forward.circle")
                    }
                    detail(plan.lastTrainedDescription(now: now), systemImage: "clock")
                }
                .padding(.top, 2)
                if let mesocycle = plan.activeMesocycle, let index = mesocycle.weekIndex(at: now) {
                    MesocycleProgress(mesocycle: mesocycle, currentIndex: index)
                        .padding(.top, GravitySpacing.xxSmall)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func detail(_ text: String, systemImage: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.caption)
                .foregroundStyle(GravityColor.textTertiary)
                .accessibilityHidden(true)
            Text(text)
                .font(.footnote)
                .foregroundStyle(GravityColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var actions: some View {
        Button("Öffnen und bearbeiten", systemImage: "square.and.pencil", action: onOpen)
        Button("Duplizieren", systemImage: "plus.square.on.square", action: onDuplicate)
        Button("Löschen", systemImage: "trash", role: .destructive, action: onDelete)
    }
}

/// Fortschritt im Mesozyklus: ein Segment je Woche, die aktuelle hervorgehoben, Deload gestrichelt.
struct MesocycleProgress: View {
    let mesocycle: Mesocycle
    let currentIndex: Int
    var showsLabel = true

    var body: some View {
        let weeks = mesocycle.orderedWeeks
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 3) {
                ForEach(Array(weeks.enumerated()), id: \.element.id) { index, week in
                    Capsule()
                        .fill(fill(index: index))
                        .overlay {
                            if week.isDeload {
                                Capsule().strokeBorder(GravityColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                            }
                        }
                        .frame(height: 6)
                }
            }
            if showsLabel {
                Text(Self.label(weeks: weeks, index: currentIndex))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(GravityColor.textSecondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.label(weeks: weeks, index: currentIndex))
    }

    private func fill(index: Int) -> Color {
        if index < currentIndex { return GravityColor.strength.opacity(0.45) }
        if index == currentIndex { return GravityColor.strength }
        return GravityColor.surfaceElevated
    }

    static func label(weeks: [MesocycleWeek], index: Int) -> String {
        guard weeks.indices.contains(index) else { return "" }
        return weeks[index].isDeload
            ? String(localized: "Deload-Woche · \(index + 1) von \(weeks.count)")
            : String(localized: "Woche \(index + 1) von \(weeks.count)")
    }
}

extension Plan {
    /// Trainingstage hintereinander, z. B. „Push · Pull · Beine“.
    var dayList: String {
        let names = orderedDays.map(\.name)
        return names.isEmpty ? String(localized: "Noch keine Trainingstage") : names.joined(separator: " · ")
    }

    /// Zuletzt abgeschlossenes Training aus diesem Plan.
    var lastWorkout: Workout? {
        orderedDays
            .flatMap { day in (day.workouts ?? []).filter { $0.endedAt != nil } }
            .max { $0.startedAt < $1.startedAt }
    }

    /// „Zuletzt: Push, gestern“ bzw. „Noch nicht trainiert“.
    func lastTrainedDescription(now: Date = .now, calendar: Calendar = .current) -> String {
        guard let workout = lastWorkout else { return String(localized: "Noch nicht trainiert") }
        let name = workout.planDay?.name ?? workout.displayTitle
        let start = calendar.startOfDay(for: workout.startedAt)
        let days = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: now)).day ?? 0
        let when: String = switch days {
        case ...0: String(localized: "heute")
        case 1: String(localized: "gestern")
        default: String(localized: "vor \(days) Tagen")
        }
        return String(localized: "Zuletzt: \(name), \(when)")
    }
}

extension Plan {
    /// Woche im laufenden Mesozyklus, z. B. „Woche 2 von 5“ oder „Deload-Woche“.
    var weekDescription: String? {
        guard let mesocycle = activeMesocycle, let index = mesocycle.weekIndex(at: .now) else { return nil }
        return mesocycle.orderedWeeks[index].isDeload
            ? String(localized: "Deload-Woche")
            : String(localized: "Woche \(index + 1) von \(mesocycle.orderedWeeks.count)")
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
            PanelIcon(systemImage: "doc.on.doc.fill", tint: GravityColor.cardio, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(template.name)
                    .font(.headline)
                    .foregroundStyle(GravityColor.textPrimary)
                Text(template.orderedExercises.compactMap { $0.exercise?.name }.joined(separator: ", "))
                    .font(.footnote)
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            RoundIconButton("\(template.name) starten", systemImage: "play.fill", action: onStart)
                .disabled(!canStart)
        }
        .contentShape(.rect)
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
            GravityForm {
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
        .gravitySheet()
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

    /// Eckdaten eines laufenden Blocks; Woche und Wechsel stehen oben im Kopf des Plans.
    private func running(_ mesocycle: Mesocycle) -> some View {
        GravityPanel("Mesozyklus") {
            PanelRow("Gestartet", value: GravityFormat.day(mesocycle.startDate), systemImage: "calendar", color: GravityColor.strength)
            PanelRow("Wochen", value: "\(mesocycle.orderedWeeks.count)", systemImage: "chart.bar.fill", color: GravityColor.strength)
            if let increase = mesocycle.weeklyIncreasePercent, increase > 0 {
                PanelRow(
                    "Steigerung je Woche",
                    value: "+\(GravityFormat.number(increase)) %",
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
