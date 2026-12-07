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
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(GravityColor.textTertiary)
            }
            Button {
                newName = day.name
                isRenaming = true
            } label: {
                Text(day.name)
                    .font(.largeTitle.bold())
                    .foregroundStyle(GravityColor.textPrimary)
                    .multilineTextAlignment(.leading)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Umbenennen")
            Text("\(entries.count) Übungen · \(sets) Sätze")
                .font(.headline)
                .foregroundStyle(GravityColor.textSecondary)
                .contentTransition(.numericText())
        }
        .padding(.top, GravitySpacing.xSmall)
        .id(revision)
    }

    private func cards(_ entries: [PlanExercise]) -> some View {
        VStack(spacing: GravitySpacing.xSmall) {
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                if index > 0 {
                    SupersetLink(isLinked: isLinked(entries[index - 1], entry)) {
                        run { try repository.toggleSuperset(entries[index - 1]) }
                    }
                }
                PlanExerciseCard(
                    entry: entry,
                    index: index,
                    count: entries.count,
                    revision: revision,
                    repository: repository,
                    onAction: handle,
                    mutate: run
                )
            }
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Schließen", systemImage: "xmark") { dismiss() }
        }
        ToolbarItem(placement: .primaryAction) {
            Menu("Mehr", systemImage: "ellipsis") {
                Button("Umbenennen", systemImage: "pencil") {
                    newName = day.name
                    isRenaming = true
                }
                Button("Trainingstag löschen", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
            }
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
                try repository.addExercise(exercise, variant: exercise.activeVariants.first, to: day)
            }
        }
        if exercises.count == 1 {
            toast = String(localized: "1 Übung hinzugefügt")
        } else {
            toast = String(localized: "\(exercises.count) Übungen hinzugefügt")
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

/// Verbindungsknopf zwischen zwei Karten: verbindet sie zum Supersatz oder löst ihn (PL-05).
/// Mit Beschriftung statt nur Kettenglied, damit klar ist, was der Knopf tut.
struct SupersetLink: View {
    let isLinked: Bool
    let action: () -> Void

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            line
            Button(action: action) {
                Label(isLinked ? "Supersatz" : "Supersatz bilden", systemImage: isLinked ? "link" : "plus")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(isLinked ? AnyShapeStyle(GravityColor.strength) : AnyShapeStyle(GravityColor.textSecondary))
                    .lineLimit(1)
                    .padding(.horizontal, GravitySpacing.small)
                    .frame(minHeight: 34)
                    .background(
                        isLinked ? AnyShapeStyle(GravityColor.strength.opacity(0.18)) : AnyShapeStyle(GravityColor.surface),
                        in: .capsule
                    )
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isLinked ? "Supersatz lösen" : "Mit der nächsten Übung zum Supersatz verbinden")
            line
        }
        .padding(.vertical, 2)
    }

    private var line: some View {
        Rectangle()
            .fill(isLinked ? GravityColor.strength.opacity(0.5) : GravityColor.hairline)
            .frame(height: 1)
    }
}
