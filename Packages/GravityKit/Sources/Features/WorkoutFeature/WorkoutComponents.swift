import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

/// Übungsauswahl, die das App-Target aus dem ExercisesFeature hereinreicht (architecture.md, Abschnitt 2.1).
public typealias ExercisePickerProvider = PickerProvider<Exercise>

/// Liste der Übungen eines Trainings plus „Übung hinzufügen“. Gemeinsam für live und nachgetragen.
struct WorkoutExerciseList: View {
    let editor: WorkoutEditor
    let picker: ExercisePickerProvider
    let exerciseRepository: any ExerciseRepository

    @State private var isPicking = false
    @State private var noteEntry: WorkoutExercise?
    @State private var swappingEntry: WorkoutExercise?
    @State private var isEndTargeted = false
    @State private var dragTracker = ExerciseDragTracker()
    @State private var platesEntry: WorkoutExercise?
    @State private var lastTimeEntry: WorkoutExercise?
    @State private var settingsEntry: WorkoutExercise?

    var body: some View {
        let current = editor.mode == .live ? editor.currentExercise : nil
        let exercises = editor.exercises
        VStack(spacing: 0) {
            ForEach(exercises) { entry in
                if entry.id != exercises.first?.id {
                    SupersetLink(editor: editor, tracker: dragTracker, entry: entry)
                } else if exercises.count > 1 {
                    ExerciseDropGap(editor: editor, tracker: dragTracker, before: entry)
                }
                SupersetBracket(isActive: entry.supersetGroup != nil) {
                    ExerciseCard(editor: editor, entry: entry, isCurrent: entry.id == current?.id, dragTracker: dragTracker) { action in
                        switch action {
                        case .editNote(let entry): noteEntry = entry
                        case .resolveNote(let note): resolve(note)
                        case .swap(let entry): swappingEntry = entry
                        case .plates(let entry): platesEntry = entry
                        case .lastTime(let entry): lastTimeEntry = entry
                        case .machineSettings(let entry): settingsEntry = entry
                        }
                    }
                }
            }
            if exercises.isEmpty {
                // Leerer Start wie bei Bevel: Hinweis und ein Knopf mittig statt einer leeren Liste.
                PanelEmptyState(
                    "Keine Übungen hinzugefügt",
                    message: "Tippe auf „Übungen hinzufügen“, um Übungen zu deinem Training hinzuzufügen.",
                    systemImage: "dumbbell.fill",
                    tint: GravityColor.strength,
                    isFramed: false,
                    buttonTitle: String(localized: "Übungen hinzufügen")
                ) {
                    isPicking = true
                }
                .padding(.top, GravitySpacing.xLarge)
            } else {
                VStack(spacing: GravitySpacing.xSmall) {
                    MoveDropIndicator(isTargeted: isEndTargeted)
                    AddExerciseButton { isPicking = true }
                }
                .padding(.top, GravitySpacing.xSmall)
                // Eine gezogene Übung hier loslassen schiebt sie ans Ende.
                .exerciseDropTarget(editor: editor, tracker: dragTracker, isTargeted: $isEndTargeted) { dragged in
                    editor.moveToEnd(dragged)
                }
                .animation(.snappy, value: isEndTargeted)
            }
        }
        .gravityHaptic(.setCompleted, trigger: editor.completedSetCount)
        .sheet(isPresented: $isPicking) {
            picker.make { editor.add($0) }
        }
        .sheet(item: $noteEntry) { entry in
            WorkoutNoteSheet(entry: entry, repository: exerciseRepository)
        }
        .sheet(item: $swappingEntry) { entry in
            let all = (try? exerciseRepository.exercises(includeArchived: false)) ?? []
            SwapExerciseSheet(editor: editor, entry: entry, candidates: entry.exercise?.replacementCandidates(among: all) ?? [])
        }
        .sheet(item: $platesEntry) { entry in
            if let calculator = editor.plateCalculator(for: entry) {
                PlateSheet(editor: editor, entry: entry, calculator: calculator)
            }
        }
        .sheet(item: $lastTimeEntry) { entry in
            LastTimeSheet(
                name: entry.exercise?.name ?? String(localized: "Übung"),
                kind: entry.exercise?.kind ?? .weightReps,
                performance: editor.lastPerformance(for: entry)
            )
        }
        .sheet(item: $settingsEntry) { entry in
            MachineSettingsSheet(editor: editor, entry: entry)
        }
        .errorAlert(Binding { editor.errorMessage } set: { editor.errorMessage = $0 })
    }

    /// Hakt eine angeheftete Notiz ab: Sie wird gelöscht und verschwindet aus allen Trainings.
    private func resolve(_ note: ExerciseNote) {
        var pinned = PinnedNotes.load()
        pinned.set(false, for: note.id)
        withAnimation(.snappy) {
            do {
                try exerciseRepository.delete(note)
            } catch {
                editor.errorMessage = error.localizedDescription
            }
            pinned.save()
        }
    }
}

/// Oranger Balken links neben Übungen eines Supersatzes (Variante 10A). Zusammen mit dem Balken in
/// `SupersetLink` ergibt das eine durchgehende Klammer über alle verbundenen Karten.
struct SupersetBracket<Content: View>: View {
    let isActive: Bool
    @ViewBuilder let content: Content

    static var width: CGFloat { 4 }
    static var spacing: CGFloat { GravitySpacing.xSmall }

    var body: some View {
        HStack(spacing: isActive ? Self.spacing : 0) {
            if isActive {
                Self.bar
            }
            content
        }
    }

    static var bar: some View {
        RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(GravityColor.strength)
            .frame(width: width)
    }
}

/// Verbindung zwischen zwei Übungskarten. Ein Tipp verbindet sie zum Supersatz bzw. löst ihn (WO-05).
/// Verbunden: Die Klammer läuft weiter, daneben „Supersatz“ und der Knopf zum Lösen.
/// Eine hierher gezogene Übung wird zwischen die beiden Karten verschoben.
struct SupersetLink: View {
    let editor: WorkoutEditor
    let tracker: ExerciseDragTracker
    /// Die untere der beiden Übungen.
    let entry: WorkoutExercise
    @State private var isMoveTarget = false

    var body: some View {
        let isLinked = editor.isLinkedToPrevious(entry)
        Group {
            if isLinked {
                HStack(spacing: SupersetBracket<EmptyView>.spacing) {
                    SupersetBracket<EmptyView>.bar
                    Text("Supersatz · abwechselnd")
                        .font(.gravity(.caption, weight: .semibold))
                        .foregroundStyle(GravityColor.strength)
                    Spacer()
                    linkButton(isLinked: true)
                }
            } else {
                HStack(spacing: GravitySpacing.small) {
                    line
                    linkButton(isLinked: false)
                    line
                }
                .padding(.horizontal, GravitySpacing.large)
            }
        }
        .padding(.vertical, isLinked ? 0 : GravitySpacing.xSmall)
        .overlay {
            MoveDropIndicator(isTargeted: isMoveTarget)
        }
        .contentShape(.rect)
        .exerciseDropTarget(editor: editor, tracker: tracker, isTargeted: $isMoveTarget) { dragged in
            editor.move(dragged, before: entry)
        }
        .animation(.snappy, value: isMoveTarget)
        .animation(.snappy, value: isLinked)
        .sensoryFeedback(.selection, trigger: isLinked)
    }

    private func linkButton(isLinked: Bool) -> some View {
        let previous = previousEntry
        return Button {
            if let previous { editor.toggleSuperset(previous) }
        } label: {
            Image(systemName: "link")
                .font(.gravity(.footnote, weight: .bold))
                .foregroundStyle(isLinked ? GravityColor.strength : GravityColor.textTertiary)
                .frame(width: 34, height: 34)
                .background(isLinked ? GravityColor.strength.opacity(0.16) : GravityColor.surface, in: .circle)
                .frame(width: 44, height: 44)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .disabled(previous == nil)
        .accessibilityLabel(isLinked ? "Supersatz lösen" : "Mit vorheriger Übung zum Supersatz verbinden")
    }

    private var previousEntry: WorkoutExercise? {
        let exercises = editor.exercises
        guard let index = exercises.firstIndex(where: { $0.id == entry.id }), index > 0 else { return nil }
        return exercises[index - 1]
    }

    private var line: some View {
        Rectangle()
            .fill(GravityColor.hairline)
            .frame(height: 1)
    }
}

/// „Übung hinzufügen“ als gestrichelte Fläche am Ende der Liste.
struct AddExerciseButton: View {
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text("Übung hinzufügen")
                    .font(.gravity(.headline))
                    .foregroundStyle(GravityColor.textPrimary)
                Spacer()
                Image(systemName: "plus")
                    .font(.gravity(.headline))
                    .foregroundStyle(GravityColor.textPrimary)
                    .frame(width: 36, height: 36)
                    .background(GravityColor.surfaceElevated, in: .circle)
            }
            .padding(.leading, GravitySpacing.medium)
            .padding(.trailing, GravitySpacing.small)
            .frame(minHeight: 60)
            .background {
                RoundedRectangle(cornerRadius: GravityRadius.tile, style: .continuous)
                    .strokeBorder(GravityColor.muted, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// Schnelle Notiz zur Übung bzw. zum gewählten Gerät während des Trainings (EX-08).
struct WorkoutNoteSheet: View {
    let entry: WorkoutExercise
    let repository: any ExerciseRepository

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var forVariantOnly = true
    /// Angeheftet = Erinnerung fürs nächste Mal („Griff enger“), die oben steht, bis man sie abhakt (EX-13).
    @State private var isPinned = true

    var body: some View {
        NavigationStack {
            GravityForm {
                TextField(isPinned ? "z. B. Griff enger" : "z. B. Sitz Stufe 4", text: $text, axis: .vertical)
                    .lineLimit(2...6)
                Section {
                    Toggle("Bis zum Abhaken oben anheften", isOn: $isPinned)
                    if let variant = entry.variant {
                        Toggle("Nur für \(variant.name)", isOn: $forVariantOnly)
                    }
                } footer: {
                    Text(isPinned
                        ? "Steht bei jedem Training oben an der Übung, bis du sie abhakst."
                        : "Bleibt dauerhaft an der Übung, z. B. für feste Einstellungen.")
                }
            }
            .navigationTitle("Notiz")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbarItem("Abbrechen") { dismiss() }
                ConfirmToolbarItem("Sichern", isEnabled: !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, action: save)
            }
        }
        .presentationDetents([.medium])
        .gravitySheet()
    }

    private func save() {
        guard let exercise = entry.exercise else { return }
        guard let note = try? repository.saveNote(text, to: nil, of: exercise, variant: forVariantOnly ? entry.variant : nil) else {
            return
        }
        if isPinned {
            var pinned = PinnedNotes.load()
            pinned.set(true, for: note.id)
            pinned.save()
        }
        dismiss()
    }
}
