import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

/// Eingabe-Blatt für einen ganzen Satz (WO-04), in zwei umschaltbaren Darstellungen (`SetKeypadStyle`):
///
/// - Stufen (Variante 8B): Gewicht aus den Stufen des Geräts antippen, dann Wdh. aus einem Zahlenraster.
///   Jeder Tipp springt zum nächsten Feld, zwei Tipps pro Satz.
/// - Ziffernblock: Gewicht tippen, „Weiter“, Wdh. tippen, „Abhaken“. ± geht eine Stufe weiter
///   (Gewichte nur auf Stufen, die es am Gerät gibt).
///
/// Bei Unilateral-Übungen folgen links und rechts nacheinander. Felder lassen sich direkt antippen.
struct SetKeypadSheet: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise
    /// Satzgruppe über ihre Reihenfolge, damit der Block nach jeder Änderung den aktuellen Stand liest.
    let order: Int
    let startField: SetField

    @Environment(\.dismiss) private var dismiss
    @State private var index = 0
    /// Getippter Text des aktuellen Felds; leer = Wert bleibt, wie er ist.
    @State private var text = ""
    @State private var didSelectStart = false
    @AppStorage(WorkoutPreferences.keypadStyleKey) private var style = SetKeypadStyle.steps

    private var kind: ExerciseKind {
        entry.exercise?.kind ?? .weightReps
    }

    private var group: SetGroup? {
        _ = editor.revision
        return entry.setGroups.first { $0.order == order }
    }

    /// Alle Felder des Satzes in Eingabe-Reihenfolge.
    private var fields: [KeypadField] {
        guard let group else { return [] }
        let hasLoad = kind == .weightReps || kind == .weightedBodyweight || kind == .assistedBodyweight
        // Einseitig in einer Zeile: ein Gewicht für beide Seiten, dann Wdh. links und rechts (WO-08).
        if let pair = group.unilateralPair, UnilateralSetInputs.fits(kind, left: pair.left, right: pair.right) {
            let load = hasLoad ? [KeypadField(set: pair.left, field: .load, mirrors: [pair.right])] : []
            return load + [KeypadField(set: pair.left, field: .reps), KeypadField(set: pair.right, field: .reps)]
        }
        return group.userSets.flatMap { set -> [KeypadField] in
            (hasLoad ? [KeypadField(set: set, field: .load)] : []) + [KeypadField(set: set, field: .reps)]
        }
    }

    var body: some View {
        let fields = fields
        let current = fields.indices.contains(index) ? fields[index] : nil
        VStack(spacing: GravitySpacing.medium) {
            header
            if hasPerHandSwitch {
                PerHandSwitch(isPerHand: Binding(
                    get: { editor.isWeightPerHand(entry) },
                    set: { editor.setWeightPerHand($0, for: entry) }
                ))
            }
            HStack(spacing: GravitySpacing.xSmall) {
                ForEach(Array(fields.enumerated()), id: \.offset) { offset, field in
                    fieldBox(field, isSelected: offset == index) {
                        commit(fields)
                        index = offset
                    }
                }
            }
            if let current, current.field == .load, let hint = typedUnavailableWeight(current) {
                Text(hint)
                    .font(.gravity(.footnote, weight: .semibold))
                    .foregroundStyle(GravityColor.warning)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if style == .steps, let current {
                stepPicker(current, fields: fields)
                    .frame(maxHeight: .infinity, alignment: .top)
                stepActionRow(fields)
            } else {
                numberPad(current)
                actionRow(fields)
            }
        }
        .padding(.horizontal, GravitySpacing.screenHorizontal)
        .padding(.top, GravitySpacing.large)
        .padding(.bottom, GravitySpacing.small)
        .presentationDetents([.height((style == .steps ? 530 : 500) + (hasPerHandSwitch ? 52 : 0))])
        .presentationDragIndicator(.visible)
        .gravityTheme()
        .onAppear {
            guard !didSelectStart else { return }
            didSelectStart = true
            index = fields.firstIndex { $0.field == startField } ?? 0
        }
        .sensoryFeedback(.selection, trigger: text)
        // Nach unten wischen verliert nichts: Getipptes wird übernommen, der Satz bleibt offen.
        .onDisappear { commit(fields) }
    }

    /// Schalter „je Hand / gesamt“ nur bei Übungen mit zwei Hanteln (Kurzhantel, Kettlebell).
    private var hasPerHandSwitch: Bool {
        editor.supportsPerHandWeight(entry)
    }

    // MARK: Aufbau

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.exercise?.name ?? "")
                    .font(.gravity(.headline))
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(1)
                Text(editor.setPosition(in: entry).label)
                    .font(.gravity(.subheadline, weight: .medium))
                    .foregroundStyle(GravityColor.textTertiary)
            }
            Spacer()
            // Umschalter zwischen Stufen und Ziffernblock; das Blatt merkt sich die Wahl.
            Button {
                commit(fields)
                withAnimation(.snappy) { style = style.toggled }
            } label: {
                Label(style.toggled.title, systemImage: style == .steps ? "number" : "square.grid.3x3")
                    .font(.gravity(.footnote, weight: .semibold))
                    .foregroundStyle(GravityColor.textSecondary)
                    .padding(.horizontal, GravitySpacing.small)
                    .padding(.vertical, 7)
                    .outlineBackground(.capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Zu \(style.toggled.title) wechseln"))
        }
    }

    private func fieldBox(_ field: KeypadField, isSelected: Bool, onSelect: @escaping @MainActor () -> Void) -> some View {
        let metric = metric(for: field.field)
        let shown: String = {
            if isSelected, !text.isEmpty { return text }
            guard let value = storedValue(field) ?? placeholderValue(field) else { return "–" }
            return metric.format(value)
        }()
        let isPlaceholder = !(isSelected && !text.isEmpty) && storedValue(field) == nil
        return Button(action: onSelect) {
            VStack(spacing: 2) {
                Text(caption(for: field))
                    .font(.gravity(.caption, weight: .semibold))
                    .foregroundStyle(GravityColor.textTertiary)
                Text(shown)
                    .font(.gravity(.title, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(isPlaceholder ? GravityColor.textTertiary : GravityColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .frame(maxWidth: .infinity, minHeight: 72)
            .outlineBackground(.rect(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? GravityColor.textPrimary : .clear, lineWidth: 2)
            }
        }
        .buttonStyle(.plain)
    }

    private func numberPad(_ current: KeypadField?) -> some View {
        let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", decimalKey(current), "0", "⌫"]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: GravitySpacing.xSmall), count: 3), spacing: GravitySpacing.xSmall) {
            ForEach(keys, id: \.self) { key in
                Button {
                    press(key)
                } label: {
                    Group {
                        if key == "⌫" {
                            Image(systemName: "delete.left")
                        } else {
                            Text(key)
                        }
                    }
                    .font(.gravity(.title2, weight: .medium, design: .rounded))
                    .foregroundStyle(key.isEmpty ? .clear : GravityColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .outlineBackground(.rect(cornerRadius: 12, style: .continuous), color: key.isEmpty ? .clear : GravityColor.outline)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(key.isEmpty)
                .accessibilityLabel(key == "⌫" ? Text("Löschen") : Text(key))
            }
        }
    }

    private func actionRow(_ fields: [KeypadField]) -> some View {
        let isLast = index >= fields.count - 1
        return HStack(spacing: GravitySpacing.xSmall) {
            stepButton(fields, increase: false)
            stepButton(fields, increase: true)
            if isLast {
                // Variante 2A: Eintragen (Satz bleibt offen) oder gleich abhaken.
                SetSaveButton { save(fields) }
                SetCompleteButton {
                    commit(fields)
                    complete()
                }
            } else {
                Button {
                    commit(fields)
                    index += 1
                } label: {
                    Label("Weiter", systemImage: "arrow.right")
                        .font(.gravity(.headline))
                        .foregroundStyle(GravityColor.background)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(GravityColor.textPrimary, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func stepButton(_ fields: [KeypadField], increase: Bool) -> some View {
        Button {
            guard fields.indices.contains(index) else { return }
            let field = fields[index]
            let start = parsedText(field) ?? storedValue(field) ?? placeholderValue(field)
            let next: Double
            if field.field == .load {
                next = editor.availableWeights(for: entry).stepped(from: start, by: increase ? 1 : -1)
            } else {
                next = MetricKind.reps.stepped(start, increase: increase)
            }
            text = ""
            write(next, to: field)
        } label: {
            Image(systemName: increase ? "plus" : "minus")
                .font(.gravity(.headline))
                .foregroundStyle(GravityColor.textPrimary)
                .frame(width: 52, height: 52)
                .outlineBackground(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(increase ? Text("Eine Stufe mehr") : Text("Eine Stufe weniger"))
    }

    // MARK: Stufen (Variante 8B)

    private func stepPicker(_ field: KeypadField, fields: [KeypadField]) -> some View {
        SetStepPicker(
            field: field.field,
            unit: metric(for: .load).unit,
            selected: storedValue(field) ?? placeholderValue(field),
            isPlaceholder: storedValue(field) == nil,
            weights: editor.availableWeights(for: entry)
        ) { value in
            text = ""
            write(value, to: field)
            if index < fields.count - 1 {
                withAnimation(.snappy) { index += 1 }
            }
        }
        .id(index)
    }

    private func stepActionRow(_ fields: [KeypadField]) -> some View {
        SetStepActions {
            save(fields)
        } onComplete: {
            complete()
        }
    }
}

/// Werte lesen und schreiben, getrennt vom Aufbau des Blatts.
extension SetKeypadSheet {
    // MARK: Werte

    private func metric(for field: SetField) -> MetricKind {
        switch field {
        case .load: .weight(step: entry.exercise?.weightStep(for: entry.variant) ?? 2.5)
        case .reps: .reps
        }
    }

    private func caption(for field: KeypadField) -> String {
        let side = field.set.side == .both || !field.mirrors.isEmpty ? "" : (field.set.side == .left ? "L · " : "R · ")
        switch field.field {
        case .load:
            let prefix = kind == .weightedBodyweight ? "+" : (kind == .assistedBodyweight ? "−" : "")
            let perHand = kind == .weightReps && editor.isWeightPerHand(entry) ? " " + String(localized: "je Hand") : ""
            return side + prefix + metric(for: .load).unit + perHand
        case .reps:
            return side + String(localized: "Wdh.")
        }
    }

    private func decimalKey(_ current: KeypadField?) -> String {
        current?.field == .load ? "," : ""
    }

    private func storedValue(_ field: KeypadField) -> Double? {
        switch field.field {
        case .load: field.set.values.load(for: kind)
        case .reps: field.set.reps.map(Double.init)
        }
    }

    private func placeholderValue(_ field: KeypadField) -> Double? {
        let placeholder = editor.placeholder(for: field.set, in: entry)
        switch field.field {
        case .load: return placeholder?.load(for: kind)
        case .reps: return placeholder?.reps.map(Double.init)
        }
    }

    private func parsedText(_ field: KeypadField) -> Double? {
        text.isEmpty ? nil : metric(for: field.field).parse(text)
    }

    private func press(_ key: String) {
        switch key {
        case "⌫":
            text = String(text.dropLast())
        case ",":
            if !text.contains(",") { text = text.isEmpty ? "0," : text + "," }
        default:
            // Wdh. höchstens dreistellig, Gewichte mit bis zu zwei Nachkommastellen.
            let limit = fields.indices.contains(index) && fields[index].field == .reps ? 3 : 6
            if text.count < limit { text += key }
        }
    }

    /// Übernimmt den getippten Text ins aktuelle Feld.
    private func commit(_ fields: [KeypadField]) {
        guard fields.indices.contains(index), let value = parsedText(fields[index]) else {
            text = ""
            return
        }
        text = ""
        write(value, to: fields[index])
    }

    private func write(_ value: Double, to field: KeypadField) {
        for set in [field.set] + field.mirrors {
            editor.update(set) { values in
                switch field.field {
                case .load: values.setLoad(value, for: kind)
                case .reps: values.reps = Int(value.rounded())
                }
            }
        }
    }

    /// Übernimmt die Werte und schließt das Blatt, ohne abzuhaken (Werte vor dem Satz eintragen).
    /// Felder, die nur den grauen Vorschlag zeigen, werden dabei mit dem Vorschlag gefüllt: Was man sieht, steht dann fest.
    private func save(_ fields: [KeypadField]) {
        commit(fields)
        for field in fields where storedValue(field) == nil {
            if let value = placeholderValue(field) {
                write(value, to: field)
            }
        }
        dismiss()
    }

    private func complete() {
        if let group, !group.isCompleted {
            editor.toggleCompletion(of: group, in: entry)
        }
        dismiss()
    }

    /// Hinweis, wenn das gerade getippte Gewicht am Gerät nicht existiert.
    private func typedUnavailableWeight(_ field: KeypadField) -> String? {
        let weights = editor.availableWeights(for: entry)
        guard weights.isFixed, let typed = parsedText(field), !weights.contains(typed) else { return nil }
        let options = [weights.previous(before: typed), weights.next(after: typed)].compactMap { $0 }.map { GravityFormat.weight($0) }
        let entered = GravityFormat.weight(typed)
        guard !options.isEmpty else { return String(localized: "\(entered) gibt es an diesem Gerät nicht") }
        return String(localized: "\(entered) gibt es an diesem Gerät nicht · \(options.joined(separator: " oder "))")
    }
}

/// Ein Feld im Ziffernblock: Gewicht oder Wdh. eines Satzes (bei Unilateral je Seite).
private struct KeypadField {
    let set: SetEntry
    let field: SetField
    /// Sätze, die denselben Wert bekommen, z. B. das gemeinsame Gewicht einer einseitigen Übung.
    var mirrors: [SetEntry] = []
}

/// Hinweis unter einem Satz, wenn das Gewicht am Gerät nicht existiert, mit den passenden Stufen zum Antippen.
struct UnavailableWeightHint: View {
    let unavailable: UnavailableWeight
    let onSelect: @MainActor (Double) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            Label(
                String(localized: "\(GravityFormat.weight(unavailable.entered)) gibt es an diesem Gerät nicht"),
                systemImage: "exclamationmark.triangle.fill"
            )
            .font(.gravity(.footnote, weight: .semibold))
            .foregroundStyle(GravityColor.warning)
            HStack(spacing: GravitySpacing.xSmall) {
                ForEach([unavailable.below, unavailable.above].compactMap { $0 }, id: \.self) { weight in
                    SuggestionChip(GravityFormat.weight(weight)) { onSelect(weight) }
                }
            }
            .tint(GravityColor.textPrimary)
        }
    }
}

/// Umschalter „je Hand | gesamt“ für Kurzhanteln (Variante 3A, 15.12.2026). „je Hand“ zählt im Volumen doppelt.
private struct PerHandSwitch: View {
    @Binding var isPerHand: Bool

    var body: some View {
        HStack(spacing: 0) {
            segment(String(localized: "je Hand"), isOn: isPerHand) { isPerHand = true }
            segment(String(localized: "gesamt"), isOn: !isPerHand) { isPerHand = false }
        }
        .padding(3)
        .overlay(Capsule().strokeBorder(GravityColor.textTertiary, lineWidth: 1.5))
        .sensoryFeedback(.selection, trigger: isPerHand)
    }

    private func segment(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.gravity(.subheadline, weight: .semibold))
                .foregroundStyle(isOn ? Color.black : GravityColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 34)
                .background { if isOn { Capsule().fill(Color.white) } }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
