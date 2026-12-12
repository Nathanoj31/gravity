import DesignSystem
import Domain
import Persistence
import SwiftUI
import UIKit

/// Plan-Builder für einen Trainingstag (PL-01, PL-05): Übungen aus der Bibliothek, je Übung eine Karte
/// mit Satz-Tabelle, Pause, Zielen und Notizen; zwischen zwei Karten verbindet ein Knopf zum Supersatz.
/// Jede Änderung wird sofort gespeichert.
struct DayBuilderView: View {
    let day: PlanDay
    let repository: any PlanRepository
    let exerciseRepository: any ExerciseRepository
    let library: PickerProvider<[Exercise]>

    @Environment(\.dismiss) private var dismiss
    @State private var isPicking = false
    @State private var toast: String?
    @State private var errorMessage: String?
    /// Zählt Änderungen an Beziehungen hoch, damit Karten und Tabellen neu zeichnen.
    @State private var revision = 0
    @State private var targetsEntry: PlanExercise?
    @State private var noteDraft: NoteDraft?
    @State private var isRenaming = false
    @State private var newName = ""
    @State private var isConfirmingDelete = false
    /// Aufgeklappte Übungskarten; neu hinzugefügte Übungen starten aufgeklappt.
    @State private var expanded: Set<UUID> = []

    var body: some View {
        let entries = day.orderedExercises
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: GravitySpacing.medium) {
                    header(entries)
                    if entries.isEmpty {
                        SkeletonEmptyState(
                            "Keine Übungen hinzugefügt",
                            message: String(localized: "Tippe auf „Übungen hinzufügen“, um diesen Trainingstag zu füllen."),
                            buttonTitle: String(localized: "Übungen hinzufügen")
                        ) { isPicking = true }
                    } else {
                        cards(entries)
                    }
                }
                .padding(.horizontal, GravitySpacing.screenHorizontal)
                .padding(.bottom, GravitySpacing.large)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(GravityColor.background)
            .safeAreaInset(edge: .bottom) {
                BottomActionBar(secondary: String(localized: "Übung hinzufügen"), primary: String(localized: "Fertig")) {
                    isPicking = true
                } onPrimary: {
                    dismiss()
                }
            }
            .toolbar { toolbar }
            .gravityToast($toast)
        }
        .sheet(isPresented: $isPicking) {
            library.make { add($0) }
        }
        .sheet(item: $targetsEntry, onDismiss: refresh) { entry in
            PlanTargetsSheet(entry: entry, repository: repository)
        }
        .alert(noteDraft?.title ?? "", isPresented: noteBinding) {
            TextField("z. B. Sitz auf Stufe 4", text: noteTextBinding, axis: .vertical)
            Button("Abbrechen", role: .cancel) {}
            if noteDraft?.note != nil {
                Button("Löschen", role: .destructive) { deleteNote() }
            }
            Button("Sichern") { saveNote() }
        } message: {
            Text("Notizen siehst du auch im Training bei dieser Übung.")
        }
        .alert("Tag umbenennen", isPresented: $isRenaming) {
            TextField("Name", text: $newName)
            Button("Abbrechen", role: .cancel) {}
            Button("Sichern") { run { try repository.rename(day, to: newName) } }
        }
        .confirmationDialog("Trainingstag löschen?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                run { try repository.delete(day) }
                dismiss()
            }
        } message: {
            Text("Bisherige Trainings bleiben im Verlauf erhalten.")
        }
        .errorAlert($errorMessage)
        .gravitySheet()
    }

    // MARK: Aufbau

    private func header(_ entries: [PlanExercise]) -> some View {
        let sets = entries.reduce(0) { $0 + $1.orderedSets.count }
        return VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            if let planName = day.plan?.name {
                Text(planName.uppercased())
                    .font(.gravity(.caption, weight: .semibold))
                    .foregroundStyle(GravityColor.textTertiary)
            }
            Button {
                newName = day.name
                isRenaming = true
            } label: {
                Text(day.name)
                    .font(.gravity(.largeTitle, weight: .bold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .multilineTextAlignment(.leading)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Umbenennen")
            Text("\(GravityFormat.count(entries.count, "Übung", "Übungen")) · \(GravityFormat.count(sets, "Satz", "Sätze"))")
                .font(.gravity(.headline))
                .foregroundStyle(GravityColor.textSecondary)
                .contentTransition(.numericText())
        }
        .padding(.top, GravitySpacing.xSmall)
        .id(revision)
    }

    /// Karten in Blöcken: Supersätze teilen sich eine Fläche (Variante 13A, 09.12.2026), zwischen zwei Blöcken
    /// verbindet ein kleines „+“ sie zum Supersatz. Gelöst wird über das Menü der Karte.
    private func cards(_ entries: [PlanExercise]) -> some View {
        let blocks = SupersetBlock.blocks(entries)
        return VStack(spacing: GravitySpacing.xSmall) {
            ForEach(Array(blocks.enumerated()), id: \.element.id) { blockIndex, block in
                if blockIndex > 0, let previous = blocks[blockIndex - 1].entries.last {
                    SupersetLink {
                        run { try repository.toggleSuperset(previous) }
                    }
                }
                if block.isSuperset {
                    SupersetCardBlock {
                        ForEach(Array(block.entries.enumerated()), id: \.element.id) { offset, entry in
                            if offset > 0 {
                                Rectangle()
                                    .fill(GravityColor.hairline)
                                    .frame(height: 1)
                            }
                            card(entry, in: entries, isEmbedded: true)
                        }
                    }
                } else if let entry = block.entries.first {
                    card(entry, in: entries, isEmbedded: false)
                }
            }
        }
    }

    private func card(_ entry: PlanExercise, in entries: [PlanExercise], isEmbedded: Bool) -> some View {
        let index = entries.firstIndex { $0.id == entry.id } ?? 0
        return PlanExerciseCard(
            entry: entry,
            index: index,
            count: entries.count,
            revision: revision,
            repository: repository,
            isEmbedded: isEmbedded,
            isLinkedWithNext: index + 1 < entries.count ? isLinked(entry, entries[index + 1]) : nil,
            isExpanded: Binding {
                expanded.contains(entry.id)
            } set: { isOpen in
                if isOpen { expanded.insert(entry.id) } else { expanded.remove(entry.id) }
            },
            onAction: handle,
            mutate: run
        )
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        CloseToolbarItem { dismiss() }
        MoreMenuToolbarItem {
            Button("Umbenennen", systemImage: "pencil") {
                newName = day.name
                isRenaming = true
            }
            Button("Trainingstag löschen", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
        }
        ToolbarItemGroup(placement: .keyboard) {
            Spacer()
            Button("Fertig") {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
        }
    }

    // MARK: Aktionen

    private func add(_ exercises: [Exercise]) {
        run {
            for exercise in exercises {
                let entry = try repository.addExercise(exercise, variant: exercise.activeVariants.first, to: day)
                expanded.insert(entry.id)
            }
        }
        if exercises.count == 1 {
            toast = String(localized: "1 Übung hinzugefügt")
        } else {
            toast = String(localized: "\(GravityFormat.count(exercises.count, "Übung", "Übungen")) hinzugefügt")
        }
    }

    private func handle(_ action: PlanCardAction) {
        switch action {
        case .editTargets(let entry):
            targetsEntry = entry
        case .addNote(let entry):
            guard let exercise = entry.exercise else { return }
            noteDraft = NoteDraft(exercise: exercise, variant: entry.variant, note: nil, text: "")
        case .editNote(let note):
            guard let exercise = note.exercise else { return }
            noteDraft = NoteDraft(exercise: exercise, variant: note.variant, note: note, text: note.text)
        }
    }

    private func saveNote() {
        guard let draft = noteDraft else { return }
        let text = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
        run {
            if text.isEmpty {
                if let note = draft.note { try exerciseRepository.delete(note) }
            } else {
                _ = try exerciseRepository.saveNote(text, to: draft.note, of: draft.exercise, variant: draft.variant)
            }
        }
        noteDraft = nil
    }

    private func deleteNote() {
        guard let note = noteDraft?.note else { return }
        run { try exerciseRepository.delete(note) }
        noteDraft = nil
    }

    private func isLinked(_ previous: PlanExercise, _ entry: PlanExercise) -> Bool {
        previous.supersetGroup != nil && previous.supersetGroup == entry.supersetGroup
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
        withAnimation(.snappy) { revision += 1 }
    }

    // MARK: Notiz-Dialog

    private var noteBinding: Binding<Bool> {
        Binding {
            noteDraft != nil
        } set: { isPresented in
            if !isPresented { noteDraft = nil }
        }
    }

    private var noteTextBinding: Binding<String> {
        Binding {
            noteDraft?.text ?? ""
        } set: { text in
            noteDraft?.text = text
        }
    }
}

/// Notiz zu einer Übung, die gerade angelegt oder bearbeitet wird (EX-08).
struct NoteDraft {
    let exercise: Exercise
    let variant: ExerciseVariant?
    let note: ExerciseNote?
    var text: String

    var title: String {
        if note == nil {
            String(localized: "Notiz hinzufügen")
        } else {
            String(localized: "Notiz bearbeiten")
        }
    }
}

/// Kleiner „+“-Knopf zwischen zwei Karten: verbindet sie zum Supersatz (PL-05).
struct SupersetLink: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.gravity(.caption, weight: .bold))
                .foregroundStyle(GravityColor.textTertiary)
                .frame(width: 28, height: 22)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityLabel("Mit der nächsten Übung zum Supersatz verbinden")
    }
}

/// Gemeinsame Fläche eines Supersatzes im Builder: Überschrift, Akzentstreifen links, Karten durch Linien getrennt.
struct SupersetCardBlock<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Text("Supersatz · im Wechsel, Pause erst danach")
                .font(.gravity(.caption, weight: .semibold))
                .foregroundStyle(GravityColor.Data.strength)
            content
        }
        .padding(GravitySpacing.medium)
        .panelSurface()
        .overlay(alignment: .leading) {
            Capsule()
                .fill(GravityColor.Data.strength)
                .frame(width: 3)
                .padding(.vertical, GravitySpacing.medium)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Supersatz")
    }
}
