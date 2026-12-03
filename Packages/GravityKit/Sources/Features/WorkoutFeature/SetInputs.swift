import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Eingabefelder eines Satzes, passend zum Übungstyp (EX-03, WO-03, WO-09, WO-10).
struct SetInputs: View {
    let kind: ExerciseKind
    let values: SetValues
    let placeholder: SetValues?
    let weightStep: Double
    let onChange: @MainActor (_ change: (inout SetValues) -> Void) -> Void

    var body: some View {
        switch kind {
        case .weightReps:
            pair(stepper(.weight(step: weightStep), \.weight), stepper(.reps, \.reps))
        case .bodyweight:
            stepper(.reps, \.reps)
        case .weightedBodyweight:
            pair(labeled("+", stepper(.weight(step: weightStep), \.addedWeight)), stepper(.reps, \.reps))
        case .assistedBodyweight:
            pair(labeled("−", stepper(.weight(step: weightStep), \.assistWeight)), stepper(.reps, \.reps))
        case .duration:
            stepper(.seconds, \.durationSeconds)
        case .cardio:
            CardioInputs(values: values, placeholder: placeholder, onChange: onChange)
        }
    }

    private func pair(_ first: some View, _ second: some View) -> some View {
        HStack(spacing: GravitySpacing.xSmall) {
            first
            Text("×")
                .foregroundStyle(GravityColor.textTertiary)
                .accessibilityHidden(true)
            second
        }
    }

    private func labeled(_ prefix: String, _ content: some View) -> some View {
        HStack(spacing: 2) {
            Text(prefix)
                .font(.footnote.weight(.bold))
                .foregroundStyle(GravityColor.textSecondary)
            content
        }
    }

    private func stepper(_ metric: MetricKind, _ keyPath: WritableKeyPath<SetValues, Double?>) -> some View {
        ValueStepper(metric, value: values[keyPath: keyPath], placeholder: placeholder?[keyPath: keyPath]) { newValue in
            onChange { $0[keyPath: keyPath] = newValue }
        }
    }

    private func stepper(_ metric: MetricKind, _ keyPath: WritableKeyPath<SetValues, Int?>) -> some View {
        ValueStepper(
            metric,
            value: values[keyPath: keyPath].map { Double($0) },
            placeholder: placeholder?[keyPath: keyPath].map { Double($0) }
        ) { newValue in
            onChange { $0[keyPath: keyPath] = newValue.map { Int($0.rounded()) } }
        }
    }
}

/// Cardio-Eingabe (WO-10): Dauer und Distanz direkt, weitere Werte aufklappbar.
struct CardioInputs: View {
    let values: SetValues
    let placeholder: SetValues?
    let onChange: @MainActor (_ change: (inout SetValues) -> Void) -> Void
    @State private var showsDetails = false

    var body: some View {
        VStack(spacing: GravitySpacing.xSmall) {
            HStack(spacing: GravitySpacing.xSmall) {
                field(.seconds, \.durationSeconds)
                field(.meters, \.distanceMeters)
            }
            DisclosureGroup("Steigung, Tempo, Watt, Stufe", isExpanded: $showsDetails) {
                Grid(horizontalSpacing: GravitySpacing.xSmall, verticalSpacing: GravitySpacing.xSmall) {
                    GridRow {
                        field(.incline, \.incline)
                        field(.speed, \.speedMetersPerSecond)
                    }
                    GridRow {
                        field(.watts, \.watts)
                        levelField
                    }
                }
                .padding(.top, GravitySpacing.xxSmall)
            }
            .font(.footnote)
            .foregroundStyle(GravityColor.textSecondary)
        }
    }

    private func field(_ metric: MetricKind, _ keyPath: WritableKeyPath<SetValues, Double?>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(metric.unit.isEmpty ? metric.title : "\(metric.title) (\(metric.unit))")
                .font(.caption2)
                .foregroundStyle(GravityColor.textTertiary)
            ValueStepper(metric, value: values[keyPath: keyPath], placeholder: placeholder?[keyPath: keyPath]) { newValue in
                onChange { $0[keyPath: keyPath] = newValue }
            }
        }
    }

    private var levelField: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(MetricKind.level.title)
                .font(.caption2)
                .foregroundStyle(GravityColor.textTertiary)
            ValueStepper(.level, value: values.level.map { Double($0) }, placeholder: placeholder?.level.map { Double($0) }) { newValue in
                onChange { $0.level = newValue.map { Int($0.rounded()) } }
            }
        }
    }
}
