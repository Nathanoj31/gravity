import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Übersicht eines Plans (PL-01 bis PL-03): nächster Tag mit Start, Trainingstage als Karten,
/// Mesozyklus. Ein Tag öffnet den Plan-Builder.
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
                    }
                    .contextMenu { dayMenu(day, index: index, count: days.count) }
                }
                Button {
                    newDayName = ""
                    isAddingDay = true
                } label: {
                    Label("Trainingstag hinzufügen", systemImage: "plus")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .foregroundStyle(GravityColor.textSecondary)
                        .overlay(
                            RoundedRectangle(cornerRadius: GravityRadius.tile, style: .continuous)
                                .strokeBorder(GravityColor.hairline, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                        )
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                Text("Gravity schlägt immer den Tag nach dem zuletzt trainierten vor. Halte eine Karte gedrückt zum Sortieren.")
                    .font(.footnote)
                    .foregroundStyle(GravityColor.textTertiary)
                    .padding(.horizontal, GravitySpacing.xxSmall)
            }
            MesocyclePanel(plan: plan, repository: repository, errorMessage: $errorMessage) { revision += 1 }
        }
        .id(revision)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu("Mehr", systemImage: "ellipsis") {
                    Button("Plan umbenennen", systemImage: "pencil") {
                        newName = plan.name
                        isRenaming = true
                    }
                    Button("Plan löschen", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
                }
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
        let exercises = days.reduce(0) { $0 + $1.orderedExercises.count }
        DetailHeader(
            value: "\(days.count)",
            unit: days.count == 1 ? String(localized: "Tag") : String(localized: "Tage"),
            caption: String(localized: "\(exercises) Übungen"),
            rating: mesocycleLabel,
            ratingColor: GravityColor.strength
        )
        if let nextDay {
            Button {
                onStart(nextDay)
            } label: {
                Label("\(nextDay.name) starten", systemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.capsule)
            .disabled(!canStart || nextDay.orderedExercises.isEmpty)
        }
    }

    private var mesocycleLabel: String? {
        guard let mesocycle = plan.activeMesocycle, let index = mesocycle.weekIndex(at: .now) else { return nil }
        return mesocycle.orderedWeeks[index].isDeload
            ? String(localized: "Deload")
            : String(localized: "Woche \(index + 1)/\(mesocycle.orderedWeeks.count)")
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

/// Karte eines Trainingstags: Name, Umfang und die Übungen mit Vorschaubildern.
struct PlanDayCard: View {
    let day: PlanDay
    let isNext: Bool
    let onOpen: () -> Void

    var body: some View {
        let entries = day.orderedExercises
        let sets = entries.reduce(0) { $0 + $1.orderedSets.count }
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: GravitySpacing.small) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        if isNext {
                            Text("Als Nächstes")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tint)
                        }
                        Text(day.name)
                            .font(.title3.bold())
                            .foregroundStyle(GravityColor.textPrimary)
                    }
                    Spacer()
                    Text("\(entries.count) Übungen · \(sets) Sätze")
                        .font(.subheadline)
                        .foregroundStyle(GravityColor.textSecondary)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(GravityColor.textTertiary)
                }
                if entries.isEmpty {
                    Text("Noch leer – tippen, um Übungen hinzuzufügen")
                        .font(.subheadline)
                        .foregroundStyle(GravityColor.textTertiary)
                } else {
                    VStack(spacing: 0) {
                        ForEach(entries.prefix(6)) { entry in
                            ExercisePreviewRow(entry: entry)
                        }
                    }
                    if entries.count > 6 {
                        Text("+ \(entries.count - 6) weitere")
                            .font(.footnote)
                            .foregroundStyle(GravityColor.textTertiary)
                    }
                }
            }
            .padding(GravitySpacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
            .contentShape(.rect(cornerRadius: GravityRadius.tile))
        }
        .buttonStyle(.plain)
    }
}

/// Eine Übung in der Tageskarte: Bild, Name, Sätze × Wdh.-Bereich.
struct ExercisePreviewRow: View {
    let entry: PlanExercise

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            ExerciseThumbnail(entry.variant?.equipment ?? entry.exercise?.equipment ?? .other, size: 34)
            Text(entry.exercise?.name ?? String(localized: "Gelöschte Übung"))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(GravityColor.textPrimary)
            if entry.supersetGroup != nil {
                Image(systemName: "link")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(GravityColor.strength)
                    .accessibilityLabel("Supersatz")
            }
            Spacer(minLength: GravitySpacing.xSmall)
            Text(summary)
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(GravityColor.textSecondary)
        }
        .lineLimit(1)
        .padding(.vertical, 5)
    }

    private var summary: String {
        let sets = entry.workingSetCount
        guard let range = entry.effectiveRepRange else { return "\(sets) ×" }
        return "\(sets) × \(range.lower)–\(range.upper)"
    }
}
