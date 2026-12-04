import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

/// Karte einer Übung im Training: Kopf mit Vorschaubild und Aktionen, Gerät und Notizen,
/// Sätze und eine Fußleiste mit „Letztes Mal“ und „Satz hinzufügen“ (WO-03 bis WO-10, EX-05, EX-08).
struct ExerciseCard: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise
    let isCurrent: Bool
    let onAction: @MainActor (ExerciseCardAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: GravitySpacing.small) {
                header
                chips
                notes
                if editor.mode == .live {
                    CoachingHints(editor: editor, entry: entry)
                }
                if entry.exercise?.kind.usesBodyweight == true && editor.currentBodyweight == nil {
                    BodyweightPrompt(editor: editor)
                }
                sets
            }
            .padding(GravitySpacing.medium)
            footer
        }
        .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
    }

    private var header: some View {
        HStack(spacing: GravitySpacing.small) {
            ExerciseThumbnail(entry: entry)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.exercise?.name ?? String(localized: "Gelöschte Übung"))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(2)
                subtitle
            }
            Spacer(minLength: GravitySpacing.xSmall)
            ExerciseActionsMenu(editor: editor, entry: entry, onAction: onAction)
        }
    }

    /// „Brust · 3 Sätze“, dazu „Jetzt“ bzw. „Supersatz“ als farbige Markierung.
    private var subtitle: some View {
        let groups = entry.setGroups
        let muscle = entry.exercise?.muscles(.primary).min { $0.rawValue < $1.rawValue }
        let parts = [muscle?.displayName, String(localized: "\(groups.count) Sätze")].compactMap { $0 }
        return HStack(spacing: GravitySpacing.xxSmall) {
            if isCurrent && editor.mode == .live {
                Text("Jetzt")
                    .foregroundStyle(.tint)
                Text("·")
            }
            if entry.supersetGroup != nil {
                Text("Supersatz")
                    .foregroundStyle(GravityColor.strength)
                Text("·")
            }
            Text(parts.joined(separator: " · "))
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(GravityColor.textTertiary)
        .lineLimit(1)
    }

    /// Gerät und „Notiz hinzufügen“ als kleine Kapseln.
    private var chips: some View {
        HStack(spacing: GravitySpacing.xSmall) {
            VariantMenu(editor: editor, entry: entry)
            if (entry.exercise?.notes(for: entry.variant) ?? []).isEmpty {
                Button {
                    onAction(.editNote(entry))
                } label: {
                    CardChip(title: String(localized: "Notiz hinzufügen"), systemImage: "doc")
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder private var notes: some View {
        let notes = entry.exercise?.notes(for: entry.variant) ?? []
        ForEach(notes) { note in
            Button {
                onAction(.editNote(entry))
            } label: {
                Label(note.text, systemImage: "note.text")
                    .font(.footnote)
                    .foregroundStyle(GravityColor.warning)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(GravitySpacing.small)
                    .background(GravityColor.warning.opacity(0.1), in: .rect(cornerRadius: GravityRadius.icon, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    private var sets: some View {
        let groups = entry.setGroups
        let nextOrder = groups.first { !$0.isCompleted }?.order
        let lastCompletedOrder = groups.last { $0.isCompleted }?.order
        return VStack(spacing: GravitySpacing.xSmall) {
            ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                SetGroupRow(
                    editor: editor,
                    entry: entry,
                    group: group,
                    number: groups[...index].count { $0.type != .warmup },
                    isNext: group.order == nextOrder,
                    asksForRIR: group.order == lastCompletedOrder && group.sets.first?.rir == nil
                )
            }
        }
        .padding(.top, GravitySpacing.xxSmall)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(GravityColor.hairline)
                .frame(height: 1)
            HStack(spacing: 0) {
                LastTimeButton(editor: editor, entry: entry)
                Rectangle()
                    .fill(GravityColor.hairline)
                    .frame(width: 1, height: 22)
                Button {
                    editor.addSet(to: entry)
                } label: {
                    Label("Satz hinzufügen", systemImage: "plus")
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(GravityColor.textPrimary)
        }
    }
}

/// Kleine Kapsel in der Übungskarte, z. B. Gerät oder „Notiz hinzufügen“.
struct CardChip: View {
    let title: String
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(GravityColor.textSecondary)
            .lineLimit(1)
            .padding(.horizontal, GravitySpacing.small)
            .padding(.vertical, 7)
            .background(GravityColor.surfaceElevated, in: .capsule)
    }
}

extension ExerciseThumbnail {
    /// Vorschaubild passend zur Übung im Training (Gerät der Variante, Region des Hauptmuskels).
    init(entry: WorkoutExercise, size: CGFloat = 48) {
        let exercise = entry.exercise
        let muscle = exercise?.muscles(.primary).min { $0.rawValue < $1.rawValue }
        self.init(
            equipment: entry.variant?.equipment ?? exercise?.equipment ?? .other,
            kind: exercise?.kind ?? .weightReps,
            region: muscle?.region,
            size: size
        )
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
                CardChip(title: entry.variant?.name ?? String(localized: "Gerät wählen"), systemImage: "gearshape")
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
            CircleIconLabel(systemImage: "ellipsis", size: 36)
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
