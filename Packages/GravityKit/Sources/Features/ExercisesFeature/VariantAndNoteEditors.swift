import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Geräte-Variante anlegen oder bearbeiten (EX-05, EX-07).
struct VariantEditorView: View {
    let exercise: Exercise
    let variant: ExerciseVariant?
    let repository: any ExerciseRepository

    @Environment(\.dismiss) private var dismiss
    @State private var draft: VariantDraft
    @State private var errorMessage: String?

    init(exercise: Exercise, variant: ExerciseVariant?, repository: any ExerciseRepository) {
        self.exercise = exercise
        self.variant = variant
        self.repository = repository
        let equipment = exercise.equipment
        _draft = State(initialValue: variant?.draft ?? VariantDraft(
            equipment: equipment,
            weightStep: equipment.defaultWeightStep,
            barWeight: equipment == .barbell ? 20 : nil,
            isPlateLoaded: equipment == .barbell || equipment == .plateLoaded,
            // Maschinen haben meist ein Steckgewicht: gleich einen üblichen Bereich vorschlagen.
            minimumWeight: equipment == .machine || equipment == .cable ? equipment.defaultWeightStep : nil,
            maximumWeight: equipment == .machine || equipment == .cable ? 100 : nil
        ))
    }

    var body: some View {
        NavigationStack {
            GravityForm {
                Section {
                    TextField("Name, z. B. „Butterfly Marke A“", text: $draft.name)
                    Picker("Equipment", selection: $draft.equipment) {
                        ForEach(Equipment.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                }
                VariantWeightsSection(draft: $draft)
                MachineSettingsSection(settings: $draft.machineSettings)
            }
            .navigationTitle(variant == nil ? "Neues Gerät" : "Gerät bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbarItem("Abbrechen") { dismiss() }
                ConfirmToolbarItem("Sichern", isEnabled: draft.isValid, action: save)
            }
            .errorAlert($errorMessage)
        }
        .gravitySheet()
    }

    private func save() {
        do {
            try repository.save(draft, to: variant, of: exercise)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Welche Gewichte ein Gerät hat (EX-07): Steckgewicht, eigene Liste, Scheiben oder nur ein Schritt.
/// Wischen, „+ Gewicht“, Dropsets und der Hinweis auf unpassende Gewichte im Training nutzen genau diese Stufen.
struct VariantWeightsSection: View {
    @Binding var draft: VariantDraft
    @State private var listText = ""

    enum Mode: String, CaseIterable, Identifiable {
        case stack
        case list
        case plates
        case stepOnly

        var id: Self { self }

        var title: String {
            switch self {
            case .stack: String(localized: "Steckgewicht")
            case .list: String(localized: "Eigene Liste")
            case .plates: String(localized: "Scheiben (plate-loaded)")
            case .stepOnly: String(localized: "Nur Schritt")
            }
        }

        var footer: String {
            switch self {
            case .stack:
                String(localized: "Gleichmäßige Stufen vom kleinsten bis zum größten Gewicht, optional mit Zusatzgewicht auf jeder Stufe.")
            case .list: String(localized: "Für unregelmäßige Stufen: alle Gewichte mit Leerzeichen getrennt, z. B. „5 10 14 18 22,5“.")
            case .plates: String(localized: "Leergewicht plus jede Kombination deiner Scheiben aus Einstellungen › Training.")
            case .stepOnly:
                String(localized: "Jedes Vielfache des Schritts ist erlaubt. Im Training gibt es dann keinen Hinweis auf unpassende Gewichte.")
            }
        }
    }

    private var mode: Mode {
        if !draft.customWeights.isEmpty { return .list }
        if draft.isPlateLoaded { return .plates }
        if draft.minimumWeight != nil, draft.maximumWeight != nil { return .stack }
        return .stepOnly
    }

    var body: some View {
        Section {
            Picker("Gewichte", selection: Binding { mode } set: { select($0) }) {
                ForEach(Mode.allCases) { Text($0.title).tag($0) }
            }
            switch mode {
            case .stack:
                weightRow("Kleinstes Gewicht", value: draft.minimumWeight) { draft.minimumWeight = $0 ?? 0 }
                weightRow("Größtes Gewicht", value: draft.maximumWeight) { draft.maximumWeight = $0 ?? draft.minimumWeight }
                stepRow
                weightRow("Zusatzgewicht", value: draft.addOnWeight, step: 0.25) { draft.addOnWeight = ($0 ?? 0) > 0 ? $0 : nil }
            case .list:
                TextField("z. B. 5 10 14 18 22,5", text: $listText)
                    .keyboardType(.numbersAndPunctuation)
                    .onChange(of: listText) { _, text in
                        let parsed = AvailableWeights.parseList(text)
                        // Leere Eingabe würde den Modus wechseln: erst übernehmen, wenn mindestens ein Gewicht steht.
                        if !parsed.isEmpty { draft.customWeights = parsed }
                    }
                weightRow("Zusatzgewicht", value: draft.addOnWeight, step: 0.25) { draft.addOnWeight = ($0 ?? 0) > 0 ? $0 : nil }
            case .plates:
                weightRow("Leergewicht (Stange/Schlitten)", value: draft.barWeight) { draft.barWeight = $0 }
            case .stepOnly:
                stepRow
            }
            if let preview {
                LabeledContent("Stufen", value: preview)
            }
        } header: {
            Text("Gewichte")
        } footer: {
            Text(mode.footer)
        }
        .onAppear {
            listText = draft.customWeights.map { GravityFormat.number($0) }.joined(separator: " ")
        }
    }

    private var stepRow: some View {
        weightRow("Gewichtsschritt", value: draft.weightStep, step: 0.25) { draft.weightStep = max($0 ?? 2.5, 0.25) }
    }

    private func weightRow(_ title: String, value: Double?, step: Double = 2.5, onChange: @escaping @MainActor (Double?) -> Void) -> some View {
        LabeledContent(title) {
            ValueStepper(.weight(step: step), value: value, onChange: onChange)
                .frame(width: 160)
        }
    }

    private func select(_ newMode: Mode) {
        switch newMode {
        case .stack:
            draft.customWeights = []
            draft.isPlateLoaded = false
            draft.minimumWeight = draft.minimumWeight ?? draft.weightStep
            draft.maximumWeight = draft.maximumWeight ?? 100
        case .list:
            draft.isPlateLoaded = false
            let stack = AvailableWeights.stack(
                minimum: draft.minimumWeight ?? draft.weightStep,
                maximum: draft.maximumWeight ?? 100,
                step: draft.weightStep
            )
            // Mit den bisherigen Stufen vorbefüllen, damit nur die abweichenden geändert werden müssen.
            draft.customWeights = stack.weights ?? [draft.weightStep]
            listText = draft.customWeights.map { GravityFormat.number($0) }.joined(separator: " ")
        case .plates:
            draft.customWeights = []
            draft.isPlateLoaded = true
            draft.barWeight = draft.barWeight ?? (draft.equipment == .barbell ? 20 : 0)
        case .stepOnly:
            draft.customWeights = []
            draft.isPlateLoaded = false
            draft.minimumWeight = nil
            draft.maximumWeight = nil
        }
    }

    /// Kurzer Überblick der Stufen, z. B. „5, 10, 15 … 100 (20 Stufen)“.
    private var preview: String? {
        guard mode != .plates else { return nil }
        let weights = draft.availableWeights(plates: [])
        guard let list = weights.weights, !list.isEmpty else { return nil }
        let format = { (value: Double) in GravityFormat.weight(value) }
        if list.count <= 6 {
            return list.map(format).joined(separator: ", ")
        }
        let head = list.prefix(3).map(format).joined(separator: ", ")
        return String(localized: "\(head) … \(format(list[list.count - 1])) (\(list.count) Stufen)")
    }
}

/// Trainingsnotiz anlegen oder bearbeiten, für alle Geräte oder ein bestimmtes (EX-08).
struct NoteEditorView: View {
    let exercise: Exercise
    let note: ExerciseNote?
    let repository: any ExerciseRepository

    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var variantID: UUID?
    @State private var errorMessage: String?

    init(exercise: Exercise, note: ExerciseNote?, repository: any ExerciseRepository, variant: ExerciseVariant? = nil) {
        self.exercise = exercise
        self.note = note
        self.repository = repository
        _text = State(initialValue: note?.text ?? "")
        _variantID = State(initialValue: note?.variant?.id ?? variant?.id)
    }

    var body: some View {
        NavigationStack {
            GravityForm {
                Section {
                    TextField("z. B. Sitz Stufe 4, Griff eng", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                }
                if !exercise.activeVariants.isEmpty {
                    Picker("Gilt für", selection: $variantID) {
                        Text("Alle Geräte").tag(UUID?.none)
                        ForEach(exercise.activeVariants) { Text($0.name).tag(UUID?.some($0.id)) }
                    }
                }
            }
            .navigationTitle(note == nil ? "Neue Notiz" : "Notiz bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbarItem("Abbrechen") { dismiss() }
                ConfirmToolbarItem("Sichern", isEnabled: !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, action: save)
            }
            .errorAlert($errorMessage)
        }
        .gravitySheet()
    }

    private func save() {
        let variant = exercise.activeVariants.first { $0.id == variantID }
        do {
            try repository.saveNote(text, to: note, of: exercise, variant: variant)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
