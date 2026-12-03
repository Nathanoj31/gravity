import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Plan bearbeiten: Name, Trainingstage in Split-Reihenfolge, Mesozyklus (PL-01 bis PL-03).
struct PlanEditorView: View {
    let plan: Plan
    let repository: any PlanRepository

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var newDayName = ""
    @State private var isConfirmingDelete = false
    @State private var errorMessage: String?
    /// Erzwingt ein Neuzeichnen nach Änderungen an Beziehungen.
    @State private var revision = 0

    var body: some View {
        List {
            Section("Name") {
                TextField("Name", text: $name)
                    .onSubmit { run { try repository.rename(plan, to: name) } }
            }

            Section {
                ForEach(plan.orderedDays) { day in
                    NavigationLink(value: PlanRoute.day(day.id)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(day.name)
                            Text(day.orderedExercises.compactMap { $0.exercise?.name }.joined(separator: ", "))
                                .font(.caption)
                                .foregroundStyle(GravityColor.textSecondary)
                                .lineLimit(2)
                        }
                    }
                }
                .onMove { source, destination in
                    let days = plan.orderedDays
                    guard let from = source.first else { return }
                    run { try repository.move(days[from], to: destination > from ? destination - 1 : destination) }
                }
                .onDelete { offsets in
                    let days = plan.orderedDays
                    run {
                        for index in offsets {
                            try repository.delete(days[index])
                        }
                    }
                }
                HStack {
                    TextField("Neuer Trainingstag", text: $newDayName)
                        .onSubmit(addDay)
                    Button("Hinzufügen", systemImage: "plus.circle.fill", action: addDay)
                        .labelStyle(.iconOnly)
                        .disabled(newDayName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } header: {
                Text("Trainingstage")
            } footer: {
                Text("Gravity schlägt immer den Tag nach dem zuletzt trainierten vor.")
            }

            MesocycleSection(plan: plan, repository: repository, errorMessage: $errorMessage)

            Section {
                Button("Plan löschen", role: .destructive) { isConfirmingDelete = true }
            }
        }
        .id(revision)
        .scrollContentBackground(.hidden)
        .background(GravityColor.background)
        .navigationTitle(plan.name)
        .toolbar { EditButton() }
        .onAppear { name = plan.name }
        .onDisappear {
            if name != plan.name, !name.trimmingCharacters(in: .whitespaces).isEmpty {
                try? repository.rename(plan, to: name)
            }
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

    private func addDay() {
        run { try repository.addDay(named: newDayName, to: plan) }
        newDayName = ""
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

/// Trainingstag bearbeiten: Übungen mit Satzzahl, Wdh.-Bereich, Ziel-RIR, Pause und Supersätzen (PL-01, PL-05).
struct PlanDayEditorView: View {
    let day: PlanDay
    let repository: any PlanRepository
    let picker: PickerProvider<Exercise>

    @State private var isPicking = false
    @State private var errorMessage: String?
    @State private var revision = 0

    var body: some View {
        let entries = day.orderedExercises
        List {
            if entries.isEmpty {
                ContentUnavailableView(
                    "Noch keine Übungen",
                    systemImage: "dumbbell",
                    description: Text("Füge Übungen hinzu. Sätze, Wdh.-Bereich und Ziel-RIR stellst du je Übung ein.")
                )
            }
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                Section {
                    PlanExerciseEditor(entry: entry, repository: repository, errorMessage: $errorMessage)
                    if index + 1 < entries.count {
                        Button(
                            isLinked(entry, entries[index + 1]) ? "Supersatz lösen" : "Supersatz mit nächster Übung",
                            systemImage: "link"
                        ) {
                            run { try repository.toggleSuperset(entry) }
                        }
                        .font(.subheadline)
                    }
                } header: {
                    HStack {
                        Text(entry.exercise?.name ?? String(localized: "Gelöschte Übung"))
                        if entry.supersetGroup != nil {
                            Text("Supersatz")
                                .foregroundStyle(GravityColor.strength)
                        }
                        Spacer()
                        Menu {
                            if index > 0 {
                                Button("Nach oben", systemImage: "arrow.up") { run { try repository.move(entry, to: index - 1) } }
                            }
                            if index + 1 < entries.count {
                                Button("Nach unten", systemImage: "arrow.down") { run { try repository.move(entry, to: index + 1) } }
                            }
                            Button("Entfernen", systemImage: "trash", role: .destructive) { run { try repository.remove(entry) } }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                        .accessibilityLabel("Aktionen")
                    }
                }
            }
            Section {
                Button("Übung hinzufügen", systemImage: "plus") { isPicking = true }
            }
        }
        .id(revision)
        .scrollContentBackground(.hidden)
        .background(GravityColor.background)
        .navigationTitle(day.name)
        .sheet(isPresented: $isPicking) {
            picker.make { exercise in
                run { try repository.addExercise(exercise, variant: exercise.activeVariants.first, to: day) }
            }
        }
        .errorAlert($errorMessage)
    }

    private func isLinked(_ entry: PlanExercise, _ next: PlanExercise) -> Bool {
        entry.supersetGroup != nil && entry.supersetGroup == next.supersetGroup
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

/// Einstellungen einer Übung im Plan.
struct PlanExerciseEditor: View {
    let entry: PlanExercise
    let repository: any PlanRepository
    @Binding var errorMessage: String?

    @State private var sets: Int
    @State private var lower: Int
    @State private var upper: Int
    @State private var rir: Int
    @State private var rest: Int

    init(entry: PlanExercise, repository: any PlanRepository, errorMessage: Binding<String?>) {
        self.entry = entry
        self.repository = repository
        _errorMessage = errorMessage
        let range = entry.effectiveRepRange
        _sets = State(initialValue: max(entry.workingSetCount, 1))
        _lower = State(initialValue: range?.lower ?? 8)
        _upper = State(initialValue: range?.upper ?? 12)
        _rir = State(initialValue: entry.effectiveTargetRIR ?? 2)
        _rest = State(initialValue: entry.effectiveRestSeconds ?? 120)
    }

    var body: some View {
        Group {
            if let variants = entry.exercise?.activeVariants, !variants.isEmpty {
                Picker("Gerät", selection: variantBinding(variants)) {
                    Text("Ohne Gerät").tag(UUID?.none)
                    ForEach(variants) { variant in
                        Text(variant.name).tag(UUID?.some(variant.id))
                    }
                }
            }
            Stepper("Arbeitssätze: \(sets)", value: $sets, in: 1...10)
                .onChange(of: sets) { _, value in save { try repository.setWorkingSetCount(value, of: entry) } }
            Stepper("Wdh. von \(lower)", value: $lower, in: 1...50)
                .onChange(of: lower) { _, value in
                    upper = max(upper, value)
                    saveTargets()
                }
            Stepper("Wdh. bis \(upper)", value: $upper, in: 1...50)
                .onChange(of: upper) { _, value in
                    lower = min(lower, value)
                    saveTargets()
                }
            Stepper("Ziel-RIR: \(rir)", value: $rir, in: 0...4)
                .onChange(of: rir) { _, _ in saveTargets() }
            Stepper("Pause: \(GravityFormat.clock(TimeInterval(rest)))", value: $rest, in: 0...600, step: 15)
                .onChange(of: rest) { _, _ in saveTargets() }
        }
    }

    private func variantBinding(_ variants: [ExerciseVariant]) -> Binding<UUID?> {
        Binding {
            entry.variant?.id
        } set: { id in
            entry.variant = variants.first { $0.id == id }
            save { try repository.save() }
        }
    }

    private func saveTargets() {
        save {
            entry.repRange = RepRange(lower: lower, upper: upper)
            entry.targetRIR = rir
            entry.restSeconds = rest
            try repository.save()
        }
    }

    private func save(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
