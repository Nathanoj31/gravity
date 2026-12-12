import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

/// Einseitige Übung in einer Zeile (WO-08): ein Gewicht für beide Seiten, daneben die Wdh. links und rechts.
///
/// Meist ist das Gewicht auf beiden Seiten gleich und nur die Wdh. unterscheiden sich. Darum gibt es ein gemeinsames
/// Gewichtsfeld; eine Änderung gilt für beide Seiten. Sind die Gewichte (z. B. aus älteren Trainings) verschieden,
/// zeigt `SetGroupRow` wieder zwei Zeilen.
struct UnilateralSetInputs: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise
    let kind: ExerciseKind
    let left: SetEntry
    let right: SetEntry
    let isCompleted: Bool
    let isCurrent: Bool
    let onTapField: (@MainActor (SetField) -> Void)?

    /// Übungsarten, die in eine Zeile passen. Zeit-Übungen behalten zwei Zeilen wegen des Halte-Timers je Seite.
    static func fits(_ kind: ExerciseKind, left: SetEntry, right: SetEntry) -> Bool {
        switch kind {
        case .weightReps, .weightedBodyweight, .assistedBodyweight:
            let leftLoad = left.values.load(for: kind)
            let rightLoad = right.values.load(for: kind)
            guard let leftLoad, let rightLoad else { return true }
            return abs(leftLoad - rightLoad) < 0.001
        case .bodyweight:
            return true
        case .duration, .cardio:
            return false
        }
    }

    var body: some View {
        HStack(spacing: GravitySpacing.xSmall) {
            if hasLoad {
                loadField
                    .layoutPriority(1)
            }
            repsField(left, side: "L")
            repsField(right, side: "R")
        }
    }

    private var hasLoad: Bool {
        kind == .weightReps || kind == .weightedBodyweight || kind == .assistedBodyweight
    }

    private var loadPrefix: String? {
        switch kind {
        case .weightedBodyweight: "+"
        case .assistedBodyweight: "−"
        default: nil
        }
    }

    private var loadField: some View {
        ValueField(
            .weight(step: entry.exercise?.weightStep(for: entry.variant) ?? 2.5),
            value: left.values.load(for: kind) ?? right.values.load(for: kind),
            placeholder: editor.placeholder(for: left, in: entry)?.load(for: kind)
                ?? editor.placeholder(for: right, in: entry)?.load(for: kind),
            prefix: loadPrefix,
            isCompleted: isCompleted,
            isCurrent: isCurrent,
            weights: editor.availableWeights(for: entry),
            onTap: tapAction(.load)
        ) { newValue in
            // Ein Gewicht für beide Seiten.
            for set in [left, right] {
                editor.update(set) { values in
                    if let newValue {
                        values.setLoad(newValue, for: kind)
                    } else {
                        values.clearLoad(for: kind)
                    }
                }
            }
        }
    }

    private func tapAction(_ field: SetField) -> (@MainActor () -> Void)? {
        guard let onTapField else { return nil }
        return { onTapField(field) }
    }

    private func repsField(_ set: SetEntry, side: String) -> some View {
        ValueField(
            .reps,
            value: set.values.reps.map(Double.init),
            placeholder: editor.placeholder(for: set, in: entry)?.reps.map(Double.init),
            prefix: side,
            isCompleted: isCompleted,
            isCurrent: isCurrent,
            onTap: tapAction(.reps)
        ) { newValue in
            editor.update(set) { $0.reps = newValue.map { Int($0.rounded()) } }
        }
        .accessibilityLabel(Text(set.side.displayName))
    }
}

/// Kapsel unter einem abgehakten einseitigen Satz: welche Seite wie viel schwächer war, z. B. „R 2 Wdh. weniger“.
struct SideDifferenceChip: View {
    let difference: SideDifference

    var body: some View {
        if let weaker = difference.weakerSide {
            Label(text(weaker), systemImage: "arrow.left.and.right")
                .font(.gravity(.footnote, weight: .semibold).monospacedDigit())
                .foregroundStyle(difference.isNotable ? GravityColor.warning : GravityColor.textSecondary)
                .padding(.horizontal, GravitySpacing.small)
                .padding(.vertical, 5)
                .background(GravityColor.surfaceElevated, in: .capsule)
                .accessibilityLabel(Text("Seitenunterschied: \(text(weaker))"))
        }
    }

    private func text(_ weaker: SetSide) -> String {
        let side = weaker == .left ? "L" : "R"
        switch difference.measure {
        case .reps:
            let count = Int(difference.gap.rounded())
            return String(localized: "\(side) \(count) Wdh. weniger")
        case .seconds:
            return String(localized: "\(side) \(Int(difference.gap.rounded())) s kürzer")
        case .strength, .volume:
            return String(localized: "\(side) \(Int(difference.percent.rounded())) % schwächer")
        }
    }
}
