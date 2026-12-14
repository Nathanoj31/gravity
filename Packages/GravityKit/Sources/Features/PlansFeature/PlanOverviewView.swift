import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Übersicht eines Plans (PL-01 bis PL-03): Umfang als beschriftete Kennzahlen, Mesozyklus-Woche
/// mit Wechsel, nächster Tag mit Start, Trainingstage als Karten. Ein Tag öffnet den Plan-Builder.
struct PlanOverviewView: View {
    let plan: Plan
    let repository: any PlanRepository
    let exerciseRepository: any ExerciseRepository
    let library: PickerProvider<[Exercise]>
    let canStart: Bool
    let onStart: @MainActor (PlanDay) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var editingDay: PlanDay?
    @State private var isAddingDay = false
    @State private var newDayName = ""
    @State private var isRenaming = false
    @State private var newName = ""
    @State private var isConfirmingDelete = false
    @State private var dayToDelete: PlanDay?
    @State private var errorMessage: String?
    /// Erzwingt ein Neuzeichnen nach Änderungen an Beziehungen.
    @State private var revision = 0

    var body: some View {
        SkeletonGate(.detail, title: plan.name) {
            page
        }
    }

    @ViewBuilder private var page: some View {
        let days = plan.orderedDays
        let nextDay = repository.nextDay(of: plan)
        DetailScreen(plan.name) {
            hero(days: days, nextDay: nextDay)
        } content: {
            VStack(alignment: .leading, spacing: GravitySpacing.small) {
                Text("Trainingstage")
                    .font(GravityFont.sectionTitle)
                    .foregroundStyle(GravityColor.textPrimary)
                ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                    PlanDayCard(day: day, isNext: day.id == nextDay?.id && days.count > 1) {
                        editingDay = day
                    } onToggleWeekday: { weekday in
                        toggle(weekday, of: day)
                    }
                    .contextMenu { dayMenu(day, index: index, count: days.count) }
                }
                Button {
                    newDayName = ""
                    isAddingDay = true
                } label: {
                    Label("Trainingstag hinzufügen", systemImage: "plus")
                        .font(.gravity(.headline))
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .foregroundStyle(GravityColor.textSecondary)
                        .overlay(
                            RoundedRectangle(cornerRadius: GravityRadius.tile, style: .continuous)
                                .strokeBorder(GravityColor.hairline, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                        )
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                Text(scheduleHint)
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.textTertiary)
                    .padding(.horizontal, GravitySpacing.xxSmall)
            }
            MesocyclePanel(plan: plan, repository: repository, errorMessage: $errorMessage) { revision += 1 }
        }
        .id(revision)
        .toolbar {
            MoreMenuToolbarItem {
                Button("Plan umbenennen", systemImage: "pencil") {
                    newName = plan.name
                    isRenaming = true
                }
                Button("Plan duplizieren", systemImage: "plus.square.on.square") {
                    run { _ = try repository.duplicate(plan) }
                }
                Button("Plan löschen", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
            }
        }
        .sheet(item: $editingDay, onDismiss: refresh, content: builder)
        .alert("Neuer Trainingstag", isPresented: $isAddingDay) {
            TextField("z. B. Beine", text: $newDayName)
            Button("Abbrechen", role: .cancel) {}
            Button("Hinzufügen") {
                var created: PlanDay?
                run { created = try repository.addDay(named: newDayName, to: plan) }
                guard let day = created else { return }
                // Erst öffnen, wenn der Dialog verschwunden ist.
                Task {
                    try? await Task.sleep(for: .milliseconds(450))
                    editingDay = day
                }
            }
        }
        .alert("Plan umbenennen", isPresented: $isRenaming) {
            TextField("Name", text: $newName)
            Button("Abbrechen", role: .cancel) {}
            Button("Sichern") { run { try repository.rename(plan, to: newName) } }
        }
        .confirmationDialog(
            "„\(dayToDelete?.name ?? "")“ löschen?",
            isPresented: Binding { dayToDelete != nil } set: { if !$0 { dayToDelete = nil } },
            titleVisibility: .visible
        ) {
            Button("Löschen", role: .destructive) {
                if let day = dayToDelete {
                    run { try repository.delete(day) }
                }
            }
        } message: {
            Text("Der Tag und seine Übungen werden aus dem Plan entfernt. Bisherige Trainings bleiben im Verlauf.")
        }
        .confirmationDialog("Plan löschen?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                run { try repository.delete(plan) }
                dismiss()
            }
        } message: {
            Text("Bisherige Trainings bleiben im Verlauf erhalten.")
        }
        .errorAlert($errorMessage)
    }

    // MARK: Kopf

    @ViewBuilder
    private func hero(days: [PlanDay], nextDay: PlanDay?) -> some View {
        PlanStats(days: days)
        if let nextDay {
            PrimaryActionButton(String(localized: "\(nextDay.name) starten"), systemImage: "play.fill") {
                onStart(nextDay)
            }
            .disabled(!canStart || nextDay.orderedExercises.isEmpty)
        }
        if let mesocycle = plan.activeMesocycle, let index = mesocycle.weekIndex(at: .now) {
            MesocycleWeekCard(mesocycle: mesocycle, currentIndex: index) { newIndex in
                run { try repository.setCurrentWeek(newIndex, of: mesocycle, now: .now) }
            } onEnd: {
                run { try repository.end(mesocycle) }
            }
        }
    }

    @ViewBuilder
    private func dayMenu(_ day: PlanDay, index: Int, count: Int) -> some View {
        Button("Bearbeiten", systemImage: "square.and.pencil") { editingDay = day }
        if index > 0 {
            Button("Nach oben", systemImage: "arrow.up") { run { try repository.move(day, to: index - 1) } }
        }
        if index + 1 < count {
            Button("Nach unten", systemImage: "arrow.down") { run { try repository.move(day, to: index + 1) } }
        }
        Button("Löschen", systemImage: "trash", role: .destructive) { dayToDelete = day }
    }

    /// Erklärt, wonach Gravity den nächsten Tag wählt: feste Wochentage oder der Reihe nach.
    private var scheduleHint: String {
        if plan.hasFixedWeekdays {
            return [
                String(localized: "Feste Tage: Gravity schlägt vor, was heute geplant ist."),
                String(localized: "Ohne Wochentage läuft der Plan wieder der Reihe nach."),
            ].joined(separator: " ")
        }
        return [
            String(localized: "Gravity schlägt den Tag nach dem zuletzt trainierten vor."),
            String(localized: "Tippe Wochentage an, um feste Tage festzulegen. Halte eine Karte gedrückt zum Sortieren."),
        ].joined(separator: " ")
    }

    /// Ein Wochentag gehört nur einem Tag; das Repository nimmt ihn den anderen Tagen weg.
    private func toggle(_ weekday: Int, of day: PlanDay) {
        var weekdays = day.weekdays
        if weekdays.contains(weekday) {
            weekdays.remove(weekday)
        } else {
            weekdays.insert(weekday)
        }
        // Ohne `run`: Das würde die Seite neu aufbauen und nach oben springen; die Karten beobachten die Tage selbst.
        do {
            try repository.setWeekdays(weekdays, of: day)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func builder(for day: PlanDay) -> some View {
        DayBuilderView(day: day, repository: repository, exerciseRepository: exerciseRepository, library: library)
            .interactiveDismissDisabled()
    }

    private func refresh() {
        revision += 1
    }

    private func run(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
        }
        revision += 1
    }
}

/// Karte eines Trainingstags: Name, Umfang, die Übungen mit Vorschaubildern und darunter die festen Wochentage
/// als Kapseln (Variante 1B, 14.12.2026). Die Kapseln liegen außerhalb des Öffnen-Knopfs, damit beide Taps eindeutig sind.
struct PlanDayCard: View {
    let day: PlanDay
    let isNext: Bool
    let onOpen: () -> Void
    let onToggleWeekday: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Button(action: onOpen) {
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            WeekdayChipRow(selection: day.weekdays, onToggle: onToggleWeekday)
                .padding(.top, GravitySpacing.xxSmall)
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelSurface()
    }

    private var content: some View {
        let entries = day.orderedExercises
        let sets = entries.reduce(0) { $0 + $1.orderedSets.count }
        return VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    if isNext {
                        Text("Als Nächstes")
                            .font(.gravity(.caption, weight: .semibold))
                            .foregroundStyle(.tint)
                    }
                    Text(day.name)
                        .font(.gravity(.title3, weight: .bold))
                        .foregroundStyle(GravityColor.textPrimary)
                }
                Spacer()
                Text("\(GravityFormat.count(entries.count, "Übung", "Übungen")) · \(GravityFormat.count(sets, "Satz", "Sätze"))")
                    .font(.gravity(.subheadline))
                    .foregroundStyle(GravityColor.textSecondary)
                Image(systemName: "chevron.right")
                    .font(.gravity(.footnote, weight: .semibold))
                    .foregroundStyle(GravityColor.textTertiary)
            }
            if entries.isEmpty {
                Text("Noch leer – tippen, um Übungen hinzuzufügen")
                    .font(.gravity(.subheadline))
                    .foregroundStyle(GravityColor.textTertiary)
            } else {
                VStack(spacing: GravitySpacing.xxSmall) {
                    ForEach(SupersetBlock.blocks(Array(entries.prefix(6)))) { block in
                        if block.isSuperset {
                            SupersetBlockView(block: block)
                        } else {
                            ForEach(block.entries) { ExercisePreviewRow(entry: $0) }
                        }
                    }
                }
                if entries.count > 6 {
                    Text("+ \(entries.count - 6) weitere")
                        .font(.gravity(.footnote))
                        .foregroundStyle(GravityColor.textTertiary)
                }
            }
        }
    }
}

/// Eine Übung in der Tageskarte: Bild, Name, Sätze × Wdh.-Bereich.
struct ExercisePreviewRow: View {
    let entry: PlanExercise

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            ExerciseThumbnail(entry: entry, size: 34)
            Text(entry.exercise?.name ?? String(localized: "Gelöschte Übung"))
                .font(.gravity(.subheadline, weight: .medium))
                .foregroundStyle(GravityColor.textPrimary)
            Spacer(minLength: GravitySpacing.xSmall)
            Text(summary)
                .font(.gravity(.subheadline))
                .monospacedDigit()
                .foregroundStyle(GravityColor.textSecondary)
        }
        .lineLimit(1)
        .padding(.vertical, 5)
    }

    private var summary: String {
        entry.setSummary
    }
}
