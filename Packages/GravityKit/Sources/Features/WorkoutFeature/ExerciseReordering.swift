import DesignSystem
import Domain
import Persistence
import SwiftUI
import UniformTypeIdentifiers
import WorkoutSession

// Umsortieren und Supersätze per Drag (WO-07, WO-13): Eine Übung am Kopf ihrer Karte lange halten und ziehen.
// - auf eine andere Karte fallen lassen: beide werden zum Supersatz verbunden,
// - in die Lücke zwischen zwei Karten: die Übung wird dorthin verschoben,
// - auf „Übung hinzufügen“: die Übung kommt ans Ende.

/// Merkt sich, welche Übung gerade gezogen wird. So muss beim Ablegen nichts asynchron geladen werden,
/// und eine Karte bietet sich nicht selbst als Ziel an, wenn man sie anhebt.
@MainActor
@Observable
final class ExerciseDragTracker {
    private(set) var draggedID: UUID?

    func begin(_ entry: WorkoutExercise) {
        draggedID = entry.id
    }

    /// Gibt die gezogene Übung zurück (sofern sie noch zum Training gehört) und beendet den Vorgang.
    func finish(in editor: WorkoutEditor) -> WorkoutExercise? {
        defer { draggedID = nil }
        guard let draggedID else { return nil }
        return editor.exercises.first { $0.id == draggedID }
    }
}

extension View {
    /// Macht die Ansicht zum Ziel für eine gezogene Übung und meldet, solange eine darüber schwebt.
    /// - Parameter excluded: Eintrag, der hier nicht abgelegt werden kann (die eigene Karte).
    func exerciseDropTarget(
        editor: WorkoutEditor,
        tracker: ExerciseDragTracker,
        excluding excluded: UUID? = nil,
        isTargeted: Binding<Bool>,
        onDrop: @escaping @MainActor (WorkoutExercise) -> Void
    ) -> some View {
        self.onDrop(
            of: [.text],
            delegate: ExerciseDropDelegate(
                editor: editor,
                tracker: tracker,
                excluded: excluded,
                isTargeted: isTargeted,
                onDrop: onDrop
            )
        )
    }

    /// Kopf einer Übungskarte als Griff zum Ziehen, mit schlanker Vorschau statt der ganzen Karte.
    func exerciseDragHandle(for entry: WorkoutExercise, tracker: ExerciseDragTracker) -> some View {
        onDrag {
            tracker.begin(entry)
            return NSItemProvider(object: entry.id.uuidString as NSString)
        } preview: {
            ExerciseDragPreview(entry: entry)
        }
    }
}

/// Nimmt gezogene Übungen an (Supersatz, Verschieben, ans Ende).
private struct ExerciseDropDelegate: DropDelegate {
    let editor: WorkoutEditor
    let tracker: ExerciseDragTracker
    let excluded: UUID?
    @Binding var isTargeted: Bool
    let onDrop: @MainActor (WorkoutExercise) -> Void

    private var acceptsDrop: Bool {
        guard let dragged = tracker.draggedID else { return false }
        return dragged != excluded
    }

    func validateDrop(info: DropInfo) -> Bool {
        acceptsDrop
    }

    func dropEntered(info: DropInfo) {
        isTargeted = acceptsDrop
    }

    func dropExited(info: DropInfo) {
        isTargeted = false
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: acceptsDrop ? .move : .forbidden)
    }

    func performDrop(info: DropInfo) -> Bool {
        isTargeted = false
        guard acceptsDrop, let entry = tracker.finish(in: editor) else { return false }
        onDrop(entry)
        return true
    }
}

/// Vorschau beim Ziehen: Vorschaubild und Name als Kapsel.
private struct ExerciseDragPreview: View {
    let entry: WorkoutExercise

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            ExerciseThumbnail(entry: entry, size: 32)
            Text(entry.exercise?.name ?? String(localized: "Übung"))
                .font(.gravity(.subheadline, weight: .semibold))
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(1)
        }
        .padding(.leading, GravitySpacing.xSmall)
        .padding(.trailing, GravitySpacing.medium)
        .padding(.vertical, GravitySpacing.xSmall)
        .background(GravityColor.surfaceElevated, in: .capsule)
    }
}

/// Hinweis auf einer Karte, über der gerade eine andere Übung schwebt: Loslassen verbindet beide.
struct SupersetDropOverlay: View {
    var body: some View {
        RoundedRectangle(cornerRadius: GravityRadius.tile, style: .continuous)
            .strokeBorder(GravityColor.strength, lineWidth: 2)
            .background(GravityColor.strength.opacity(0.08), in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
            .overlay(alignment: .top) {
                Label("Als Supersatz verbinden", systemImage: "link")
                    .font(.gravity(.footnote, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .padding(.horizontal, GravitySpacing.small)
                    .padding(.vertical, 6)
                    .background(GravityColor.strength, in: .capsule)
                    .offset(y: -14)
            }
            .allowsHitTesting(false)
            .transition(.opacity)
    }
}

/// Lücke vor der ersten Karte: nimmt eine gezogene Übung auf und schiebt sie an den Anfang.
struct ExerciseDropGap: View {
    let editor: WorkoutEditor
    let tracker: ExerciseDragTracker
    let before: WorkoutExercise
    @State private var isTargeted = false

    var body: some View {
        MoveDropIndicator(isTargeted: isTargeted)
            .frame(height: isTargeted ? 28 : 10)
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
            .exerciseDropTarget(editor: editor, tracker: tracker, isTargeted: $isTargeted) { dragged in
                editor.move(dragged, before: before)
            }
            .animation(.snappy, value: isTargeted)
    }
}

/// Linie, die zeigt, wohin eine gezogene Übung beim Loslassen rutscht.
struct MoveDropIndicator: View {
    let isTargeted: Bool

    var body: some View {
        Capsule()
            .fill(isTargeted ? GravityColor.textPrimary : .clear)
            .frame(height: 3)
            .padding(.horizontal, GravitySpacing.medium)
            .accessibilityHidden(true)
    }
}

/// „Gerät belegt“ bzw. „Übung tauschen“ (WO-13, WO-14): später machen, eine andere Übung vorziehen
/// oder gegen eine gleichwertige Übung für denselben Muskel tauschen.
struct SwapExerciseSheet: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise
    let candidates: [Exercise]
    @Environment(\.dismiss) private var dismiss

    private var isLive: Bool {
        editor.mode == .live
    }

    /// Andere Übungen dieses Trainings, die noch offen sind und stattdessen jetzt dran sein können.
    private var openOthers: [WorkoutExercise] {
        editor.exercises.filter { other in
            other.id != entry.id && other.setGroups.contains { !$0.isCompleted }
        }
    }

    /// Ersatzübungen ohne die, die ohnehin schon im Training sind.
    private var replacements: [Exercise] {
        let present = Set(editor.exercises.compactMap { $0.exercise?.id })
        return candidates.filter { !present.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            GravityList {
                if isLive {
                    Section {
                        Button {
                            editor.postpone(entry)
                            dismiss()
                        } label: {
                            row(
                                title: String(localized: "Später machen"),
                                subtitle: String(localized: "Kommt ans Ende, die anderen Übungen rücken vor"),
                                systemImage: "clock.arrow.2.circlepath"
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    if !openOthers.isEmpty {
                        Section("Stattdessen jetzt") {
                            ForEach(openOthers) { other in
                                Button {
                                    editor.move(other, before: entry)
                                    dismiss()
                                } label: {
                                    exerciseRow(
                                        thumbnail: ExerciseThumbnail(entry: other, size: 40),
                                        name: other.exercise?.name ?? String(localized: "Übung"),
                                        detail: GravityFormat.count(
                                            other.setGroups.count { !$0.isCompleted },
                                            String(localized: "offener Satz"),
                                            String(localized: "offene Sätze")
                                        )
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                Section {
                    if replacements.isEmpty {
                        Text("Keine Ersatzübung gefunden. Hinterlege Alternativen in der Übung oder gib ihr primäre Muskeln.")
                            .font(.gravity(.footnote))
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                    ForEach(replacements) { exercise in
                        Button {
                            editor.replace(entry, with: exercise)
                            dismiss()
                        } label: {
                            exerciseRow(
                                thumbnail: ExerciseThumbnail(
                                    primary: exercise.muscles(.primary),
                                    secondary: exercise.muscles(.secondary),
                                    kind: exercise.kind,
                                    size: 40
                                ),
                                name: exercise.name,
                                detail: lastTimeText(for: exercise)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("Ersatzübung")
                } footer: {
                    Text("Gleicher Muskel. Gewicht und Wdh. kommen vom letzten Mal mit dieser Übung.")
                }
            }
            .navigationTitle(isLive ? "Gerät belegt?" : "Übung tauschen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbarItem("Abbrechen") { dismiss() }
            }
        }
        .presentationDetents([.medium, .large])
        .gravitySheet()
    }

    /// „Zuletzt 60 kg × 8“ bzw. die Muskeln, wenn die Übung noch nie gemacht wurde.
    private func lastTimeText(for exercise: Exercise) -> String {
        if let top = editor.lastTopSet(of: exercise), let weight = top.weight, let reps = top.reps {
            return String(localized: "Zuletzt \(GravityFormat.weight(weight)) × \(reps)")
        }
        let muscles = exercise.muscles(.primary).map(\.displayName).sorted().joined(separator: ", ")
        return muscles.isEmpty ? String(localized: "Noch nie gemacht") : muscles
    }

    private func row(title: String, subtitle: String, systemImage: String) -> some View {
        HStack(spacing: GravitySpacing.small) {
            Image(systemName: systemImage)
                .font(.gravity(.headline))
                .foregroundStyle(GravityColor.textPrimary)
                .frame(width: 40, height: 40)
                .background(GravityColor.surfaceElevated, in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .foregroundStyle(GravityColor.textPrimary)
                Text(subtitle)
                    .font(.gravity(.caption))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
    }

    private func exerciseRow(thumbnail: ExerciseThumbnail, name: String, detail: String) -> some View {
        HStack(spacing: GravitySpacing.small) {
            thumbnail
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .foregroundStyle(GravityColor.textPrimary)
                Text(detail)
                    .font(.gravity(.caption))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
    }
}
