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
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack(spacing: GravitySpacing.small) {
                Button(action: onOpen) {
                    Text(plan.name)
                        .font(.gravity(.headline))
                        .foregroundStyle(GravityColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                Menu {
                    actions
                } label: {
                    RoundIconLabel(systemImage: "ellipsis")
                }
                .accessibilityLabel("Aktionen für \(plan.name)")
            }
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: GravitySpacing.small) {
                    dayChips
                    if let mesocycle = plan.activeMesocycle, let index = mesocycle.weekIndex(at: now) {
                        MesocycleProgress(mesocycle: mesocycle, currentIndex: index, showsLabel: false)
                    }
                    Text(footer)
                        .font(.gravity(.caption, weight: .semibold))
                        .foregroundStyle(GravityColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .contextMenu { actions }
    }

    /// Trainingstage als Kapseln in Split-Reihenfolge (Variante 6A, 09.12.2026): zuletzt trainiert mit Haken,
    /// der nächste weiß gefüllt, die übrigen grau.
    @ViewBuilder private var dayChips: some View {
        let days = plan.orderedDays
        if days.isEmpty {
            Text("Noch keine Trainingstage")
                .font(.gravity(.footnote))
                .foregroundStyle(GravityColor.textSecondary)
        } else {
            let lastDayID = plan.lastWorkout?.planDay?.id
            FlowLayout(spacing: 6) {
                ForEach(days) { day in
                    PlanDayChip(
                        name: day.name,
                        state: day.id == nextDay?.id && days.count > 1 ? .next : (day.id == lastDayID ? .done : .open)
                    )
                }
            }
        }
    }

    private var footer: String {
        let schedule = plan.hasFixedWeekdays ? String(localized: "Feste Tage") : nil
        return [schedule, plan.weekDescription, plan.lastTrainedShort(now: now)].compactMap(\.self).joined(separator: " · ")
    }

    @ViewBuilder
    private var actions: some View {
        Button("Öffnen und bearbeiten", systemImage: "square.and.pencil", action: onOpen)
        Button("Duplizieren", systemImage: "plus.square.on.square", action: onDuplicate)
        Button("Löschen", systemImage: "trash", role: .destructive, action: onDelete)
    }
}

/// Fortschritt im Mesozyklus: ein Segment je Woche, die aktuelle hervorgehoben, Deload gestrichelt.
/// Kapsel eines Trainingstags in der Plan-Karte.
struct PlanDayChip: View {
    enum Status {
        case done
        case next
        case open
    }

    let name: String
    let state: Status

    var body: some View {
        HStack(spacing: 4) {
            if state == .done {
                Image(systemName: "checkmark")
                    .font(.gravity(.caption2, weight: .bold))
            }
            Text(state == .next ? String(localized: "\(name) · als Nächstes") : name)
                .lineLimit(1)
        }
        .font(.gravity(.footnote, weight: .semibold))
        .foregroundStyle(state == .next ? GravityColor.background : GravityColor.textSecondary)
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .selectableOutlineBackground(state == .next, in: .capsule)
        .accessibilityLabel(state == .next ? String(localized: "\(name), als Nächstes") : name)
    }
}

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
                    .font(.gravity(.caption, weight: .semibold))
                    .foregroundStyle(GravityColor.textSecondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.label(weeks: weeks, index: currentIndex))
    }

    private func fill(index: Int) -> Color {
        if index < currentIndex { return GravityColor.Data.strength.opacity(0.45) }
        if index == currentIndex { return GravityColor.Data.strength }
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
    /// Letztes abgeschlossenes Training aus irgendeinem Tag des Plans.
    var lastWorkout: Workout? {
        orderedDays
            .flatMap { day in (day.workouts ?? []).filter { $0.endedAt != nil } }
            .max { $0.startedAt < $1.startedAt }
    }

    /// Kurzform für die Plan-Karte, z. B. „zuletzt gestern“; der Tag steht schon als Kapsel daneben.
    func lastTrainedShort(now: Date = .now, calendar: Calendar = .current) -> String {
        guard let workout = lastWorkout else { return String(localized: "noch nicht trainiert") }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: workout.startedAt), to: calendar.startOfDay(for: now)).day ?? 0
        return switch days {
        case ...0: String(localized: "zuletzt heute")
        case 1: String(localized: "zuletzt gestern")
        default: String(localized: "zuletzt vor \(days) Tagen")
        }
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
        let exercises = template.orderedExercises.compactMap(\.exercise)
        HStack(spacing: GravitySpacing.small) {
            VStack(alignment: .leading, spacing: 6) {
                Text(template.name)
                    .font(.gravity(.headline))
                    .foregroundStyle(GravityColor.textPrimary)
                // Muskel-Icons statt Namensliste (Variante 7A, 09.12.2026).
                HStack(spacing: 5) {
                    ForEach(Array(exercises.prefix(5).enumerated()), id: \.offset) { _, exercise in
                        ExerciseThumbnail(
                            primary: exercise.muscles(.primary),
                            secondary: exercise.muscles(.secondary),
                            kind: exercise.kind,
                            size: 28
                        )
                    }
                    Text(GravityFormat.count(exercises.count, "Übung", "Übungen"))
                        .font(.gravity(.caption))
                        .foregroundStyle(GravityColor.textSecondary)
                        .padding(.leading, 2)
                }
            }
            Spacer(minLength: 0)
            Button(action: onStart) {
                Text("Starten")
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .padding(.horizontal, GravitySpacing.small)
                    .frame(minHeight: 36)
                    .overlay(Capsule().strokeBorder(GravityColor.textPrimary.opacity(0.14), lineWidth: 1.5))
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .disabled(!canStart)
            .accessibilityLabel("\(template.name) starten")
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
                CloseToolbarItem("Abbrechen") { dismiss() }
                ConfirmToolbarItem("Anlegen", isEnabled: !name.trimmingCharacters(in: .whitespaces).isEmpty, action: create)
            }
            .errorAlert($errorMessage)
        }
        .gravityFormSheet()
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
                .font(.gravity(.body, weight: .semibold))
            }
        }
    }

    /// Eckdaten eines laufenden Blocks; Woche und Wechsel stehen oben im Kopf des Plans.
    private func running(_ mesocycle: Mesocycle) -> some View {
        GravityPanel("Mesozyklus") {
            PanelRow("Gestartet", value: GravityFormat.day(mesocycle.startDate), systemImage: "calendar", color: GravityColor.Data.strength)
            PanelRow("Wochen", value: "\(mesocycle.orderedWeeks.count)", systemImage: "chart.bar.fill", color: GravityColor.Data.strength)
            if let increase = mesocycle.weeklyIncreasePercent, increase > 0 {
                PanelRow(
                    "Steigerung je Woche",
                    value: "+\(GravityFormat.number(increase)) %",
                    systemImage: "arrow.up.right",
                    color: GravityColor.Data.strength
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
