import Analytics
import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Ziel anlegen oder ändern (AN-16): Übung, Art (Gewicht, Wdh., Halten) und Zielwert.
/// Unten steht sofort, wo du gerade stehst und was die Prognose sagt.
struct GoalEditorSheet: View {
    let request: GoalEditorRequest
    let repository: any ExerciseRepository

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @AppStorage(TrainingGoals.storageKey) private var goals = TrainingGoals()
    @State private var exercise: Exercise?
    @State private var family: GoalMetric.Family = .load
    @State private var loadReps = 1
    /// Zielwert in Anzeigeeinheiten (kg bzw. lbs, Wdh., s).
    @State private var target: Double?
    @State private var isPickingExercise = false
    @State private var didLoad = false

    var body: some View {
        NavigationStack {
            GravityForm {
                Section("Übung") {
                    Button {
                        isPickingExercise = true
                    } label: {
                        HStack {
                            Text(exercise?.name ?? String(localized: "Übung wählen"))
                                .foregroundStyle(exercise == nil ? GravityColor.textSecondary : GravityColor.textPrimary)
                            Spacer()
                            PanelChevron()
                        }
                    }
                    .buttonStyle(.plain)
                }
                if let exercise {
                    goalSection(for: exercise)
                    previewSection(for: exercise)
                }
                if case .edit(let goal) = request {
                    Section {
                        Button("Ziel löschen", role: .destructive) {
                            goals.remove(goal.id)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(isNew ? "Neues Ziel" : "Ziel bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbarItem("Abbrechen") { dismiss() }
                ConfirmToolbarItem("Sichern", isEnabled: draft != nil, action: save)
            }
            .sheet(isPresented: $isPickingExercise) {
                NavigationStack {
                    ExercisePickerView(repository: repository) { picked in
                        select(picked)
                        isPickingExercise = false
                    }
                }
                .gravitySheet()
            }
            .onAppear(perform: load)
        }
        .gravitySheet()
    }

    // MARK: Abschnitte

    @ViewBuilder
    private func goalSection(for exercise: Exercise) -> some View {
        let options = GoalMetric.options(for: exercise.kind).map(\.family)
        Section {
            if options.count > 1 {
                Picker("Art", selection: $family) {
                    ForEach(options, id: \.self) { Text(title(for: $0)).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            GoalTargetField(value: $target, unit: unit, step: step, prefix: exercise.kind == .weightedBodyweight && family == .load ? "+" : nil)
            if family == .load {
                Stepper(value: $loadReps, in: 1...12) {
                    Text(loadReps == 1 ? String(localized: "Für 1 Wdh. (Maximalkraft)") : String(localized: "Für \(loadReps) Wdh."))
                }
            }
        } header: {
            Text("Ziel")
        } footer: {
            if options.isEmpty {
                Text("Für Cardio gibt es noch keine Ziele.")
            }
        }
    }

    @ViewBuilder
    private func previewSection(for exercise: Exercise) -> some View {
        if let goal = draft {
            let progress = GoalReport.progress(for: goal, exercise: exercise)
            Section("So stehst du gerade") {
                GoalCard(progress: progress, exerciseName: exercise.name, kind: exercise.kind)
                    .padding(.vertical, GravitySpacing.xxSmall)
            }
        }
    }

    // MARK: Werte

    private var isNew: Bool {
        if case .new = request { return true }
        return false
    }

    private var metric: GoalMetric {
        switch family {
        case .load: .load(reps: loadReps)
        case .reps: .reps
        case .hold: .hold
        }
    }

    /// Das Ziel, wie es gespeichert würde; `nil`, solange etwas fehlt.
    private var draft: TrainingGoal? {
        guard let exercise, let target, target > 0,
              GoalMetric.options(for: exercise.kind).map(\.family).contains(family) else { return nil }
        let stored = family == .load ? GravityUnits.weight.kilograms(from: target) : target
        var goal: TrainingGoal
        if case .edit(let existing) = request {
            goal = existing
            // Neuer Zielwert oder neue Übung: wieder offen, damit die Prognose neu rechnet.
            if existing.exerciseID != exercise.id || existing.metric != metric || existing.target != stored {
                goal.achievedAt = nil
            }
        } else {
            goal = TrainingGoal(exerciseID: exercise.id, exerciseName: exercise.name, metric: metric, target: stored)
        }
        goal.exerciseID = exercise.id
        goal.exerciseName = exercise.name
        goal.metric = metric
        goal.target = stored
        return goal
    }

    private var step: Double {
        switch family {
        case .load: GravityUnits.displayStep(forKilograms: 2.5)
        case .reps, .hold: 1
        }
    }

    private var unit: String {
        switch family {
        case .load: GravityUnits.weight.symbol
        case .reps: String(localized: "Wdh.")
        case .hold: "s"
        }
    }

    private func title(for family: GoalMetric.Family) -> String {
        switch family {
        case .load: String(localized: "Gewicht")
        case .reps: String(localized: "Wdh.")
        case .hold: String(localized: "Halten")
        }
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        switch request {
        case .new(let preset):
            if let preset { select(preset) }
        case .edit(let goal):
            let exerciseID = goal.exerciseID
            var descriptor = FetchDescriptor<Exercise>(predicate: #Predicate { $0.id == exerciseID })
            descriptor.fetchLimit = 1
            exercise = (try? context.fetch(descriptor))?.first
            family = goal.metric.family
            if case .load(let reps) = goal.metric { loadReps = reps }
            target = goal.metric.family == .load ? GravityUnits.weight.value(fromKilograms: goal.target) : goal.target
        }
    }

    /// Neue Übung: passende Zielart wählen und den Zielwert aus dem Bestwert vorschlagen.
    private func select(_ picked: Exercise) {
        let options = GoalMetric.options(for: picked.kind).map(\.family)
        exercise = picked
        if !options.contains(family) { family = options.first ?? .load }
        guard isNew else { return }
        target = suggestedTarget(for: picked)
    }

    /// Etwas über dem aktuellen Bestwert: +10 % beim Gewicht (auf den Gewichtsschritt gerundet), sonst +2 bzw. +5 s.
    private func suggestedTarget(for exercise: Exercise) -> Double? {
        let probe = TrainingGoal(exerciseID: exercise.id, exerciseName: exercise.name, metric: metric, target: .greatestFiniteMagnitude)
        guard let best = GoalReport.progress(for: probe, exercise: exercise).best else { return nil }
        switch family {
        case .load:
            let display = GravityUnits.weight.value(fromKilograms: best * 1.1)
            return (display / step).rounded(.up) * step
        case .reps: return best.rounded(.down) + 2
        case .hold: return best.rounded(.down) + 5
        }
    }

    private func save() {
        guard let goal = draft else { return }
        goals.save(goal)
        dismiss()
    }
}

/// Zielwert mit großen − / + Knöpfen und Tastatur-Eingabe.
private struct GoalTargetField: View {
    @Binding var value: Double?
    let unit: String
    let step: Double
    let prefix: String?

    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            stepButton(increase: false)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if let prefix {
                    Text(prefix)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(GravityColor.textSecondary)
                }
                TextField("0", text: $text)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.center)
                    .font(.system(.title, design: .rounded).weight(.semibold).monospacedDigit())
                    .fixedSize()
                    .focused($isFocused)
                Text(unit)
                    .font(.headline)
                    .foregroundStyle(GravityColor.textSecondary)
            }
            .frame(maxWidth: .infinity)
            stepButton(increase: true)
        }
        .padding(.vertical, GravitySpacing.xxSmall)
        .onAppear { text = format(value) }
        .onChange(of: value) { _, newValue in
            if !isFocused { text = format(newValue) }
        }
        .onChange(of: text) { _, newValue in
            guard isFocused else { return }
            value = Double(newValue.replacingOccurrences(of: ",", with: "."))
        }
    }

    private func stepButton(increase: Bool) -> some View {
        Button {
            isFocused = false
            let current = value ?? 0
            value = max(increase ? current + step : current - step, 0)
        } label: {
            Image(systemName: increase ? "plus" : "minus")
                .font(.headline)
                .foregroundStyle(GravityColor.textPrimary)
                .frame(width: 44, height: 44)
                .background(GravityColor.surfaceElevated, in: .circle)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(increase ? Text("Mehr") : Text("Weniger"))
    }

    private func format(_ value: Double?) -> String {
        guard let value else { return "" }
        return GravityFormat.number(value, maxFractionDigits: 2)
    }
}
