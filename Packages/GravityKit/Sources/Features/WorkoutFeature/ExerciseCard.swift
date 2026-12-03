import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

/// Karte einer Übung im Training: Kopf mit Gerät und Aktionen, Notizen, Sätze (WO-03 bis WO-10, EX-05, EX-08).
struct ExerciseCard: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise
    let isCurrent: Bool
    let onAction: @MainActor (ExerciseCardAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            header
            notes
            if editor.mode == .live {
                CoachingHints(editor: editor, entry: entry)
            }
            if entry.exercise?.kind.usesBodyweight == true && editor.currentBodyweight == nil {
                BodyweightPrompt(editor: editor)
            }
            sets
            Button("Satz hinzufügen", systemImage: "plus") {
                editor.addSet(to: entry)
            }
            .font(.subheadline.weight(.semibold))
        }
        .padding(GravitySpacing.medium)
        .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        .overlay(alignment: .leading) {
            if entry.supersetGroup != nil {
                Capsule()
                    .fill(GravityColor.strength)
                    .frame(width: 4)
                    .padding(.vertical, GravitySpacing.medium)
                    .accessibilityHidden(true)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                if entry.supersetGroup != nil {
                    Text(editor.isLinkedToPrevious(entry) ? "Supersatz (Fortsetzung)" : "Supersatz")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(GravityColor.strength)
                }
                Text(entry.exercise?.name ?? String(localized: "Gelöschte Übung"))
                    .font(.headline)
                    .foregroundStyle(isCurrent ? AnyShapeStyle(TintShapeStyle.tint) : AnyShapeStyle(GravityColor.textPrimary))
                VariantMenu(editor: editor, entry: entry)
            }
            Spacer()
            ExerciseActionsMenu(editor: editor, entry: entry, onAction: onAction)
        }
    }

    @ViewBuilder private var notes: some View {
        let notes = entry.exercise?.notes(for: entry.variant) ?? []
        ForEach(notes) { note in
            Label(note.text, systemImage: "note.text")
                .font(.footnote)
                .foregroundStyle(GravityColor.warning)
        }
    }

    private var sets: some View {
        let groups = entry.setGroups
        let nextOrder = groups.first { !$0.isCompleted }?.order
        return VStack(spacing: GravitySpacing.xSmall) {
            ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                SetGroupRow(
                    editor: editor,
                    entry: entry,
                    group: group,
                    number: groups[...index].count { $0.type != .warmup },
                    isNext: group.order == nextOrder
                )
            }
        }
    }
}

/// Auswahl des Geräts (EX-05). Erscheint nur, wenn die Übung Geräte-Varianten hat.
struct VariantMenu: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise

    var body: some View {
        let variants = entry.exercise?.activeVariants ?? []
        if !variants.isEmpty {
            Menu {
                Button("Ohne Gerät") { editor.changeVariant(of: entry, to: nil) }
                ForEach(variants) { variant in
                    Button(variant.name) { editor.changeVariant(of: entry, to: variant) }
                }
            } label: {
                Label(entry.variant?.name ?? String(localized: "Gerät wählen"), systemImage: "gearshape")
                    .font(.footnote.weight(.medium))
            }
        }
    }
}

/// Aktionen einer Karte, die ein Sheet in der Liste öffnen.
enum ExerciseCardAction {
    case editNote(WorkoutExercise)
    case replace(WorkoutExercise)
    case plates(WorkoutExercise)
}

/// Aktionen einer Übung: Supersatz, Reihenfolge, „Gerät belegt“, Ersatz, Aufwärmen, Platten, Notiz, Entfernen
/// (WO-05, WO-07, WO-13 bis WO-15, EX-08).
struct ExerciseActionsMenu: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise
    let onAction: @MainActor (ExerciseCardAction) -> Void
    @State private var isConfirmingRemoval = false

    var body: some View {
        let exercises = editor.exercises
        let index = exercises.firstIndex { $0.id == entry.id } ?? 0
        Menu {
            Section {
                if editor.mode == .live, index + 1 < exercises.count, !entry.setGroups.contains(where: \.isCompleted) {
                    Button("Gerät belegt: später machen", systemImage: "clock.arrow.2.circlepath") { editor.postpone(entry) }
                }
                if !entry.setGroups.contains(where: \.isCompleted) {
                    Button("Ersatzübung …", systemImage: "arrow.triangle.swap") { onAction(.replace(entry)) }
                }
                if !editor.warmupSets(for: entry).isEmpty, !entry.setGroups.contains(where: { $0.type == .warmup }) {
                    Button("Aufwärmsätze hinzufügen", systemImage: "flame") { editor.addWarmups(to: entry) }
                }
                if editor.plateCalculator(for: entry) != nil {
                    Button("Platten …", systemImage: "circle.grid.2x1") { onAction(.plates(entry)) }
                }
            }
            if index + 1 < exercises.count {
                Button(
                    editor.continuesSuperset(entry) ? "Supersatz lösen" : "Supersatz mit nächster Übung",
                    systemImage: "link"
                ) { editor.toggleSuperset(entry) }
            }
            if index > 0 {
                Button("Nach oben", systemImage: "arrow.up") { editor.move(entry, by: -1) }
            }
            if index + 1 < exercises.count {
                Button("Nach unten", systemImage: "arrow.down") { editor.move(entry, by: 1) }
            }
            Button("Notiz", systemImage: "note.text") { onAction(.editNote(entry)) }
            Button("Übung entfernen", systemImage: "trash", role: .destructive) { isConfirmingRemoval = true }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.title3)
                .frame(width: 36, height: 36)
        }
        .accessibilityLabel("Aktionen")
        .confirmationDialog("Übung mit allen Sätzen entfernen?", isPresented: $isConfirmingRemoval, titleVisibility: .visible) {
            Button("Entfernen", role: .destructive) { editor.remove(entry) }
        }
    }
}

/// Hinweis, wenn für Bodyweight-Übungen noch kein Körpergewicht bekannt ist (WO-09).
struct BodyweightPrompt: View {
    let editor: WorkoutEditor
    @State private var isEntering = false
    @State private var text = ""

    var body: some View {
        Button {
            isEntering = true
        } label: {
            Label("Körpergewicht eintragen, damit es ins Volumen zählt", systemImage: "scalemass")
                .font(.footnote.weight(.medium))
        }
        .alert("Körpergewicht", isPresented: $isEntering) {
            TextField(GravityUnits.weight.symbol, text: $text)
                .keyboardType(.decimalPad)
            Button("Abbrechen", role: .cancel) {}
            Button("Sichern") {
                if let kilograms = MetricKind.weight(step: 0.1).parse(text), kilograms > 0 {
                    editor.logBodyweight(kilograms)
                }
            }
        } message: {
            Text("Wird gespeichert und bei Bodyweight-Sätzen eingerechnet.")
        }
    }
}
