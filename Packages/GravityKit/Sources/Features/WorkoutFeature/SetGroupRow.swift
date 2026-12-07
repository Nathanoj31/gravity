import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

/// Ein Satz im Training: Nummer bzw. Satztyp, Werte, Abhaken (WO-03 bis WO-08).
///
/// Der nächste offene Satz bekommt Vorschläge, der gerade abgehakte die RIR-Auswahl.
/// Ist er der Satz, den die schwebende Leiste unten abhakt, fehlt der Haken in der Zeile, damit es
/// für denselben Satz nur einen Knopf gibt.
struct SetGroupRow: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise
    let group: SetGroup
    /// Laufende Nummer der Arbeitssätze, für das Abzeichen.
    let number: Int
    /// Der nächste offene Satz bekommt Vorschläge.
    let isNext: Bool
    /// Der zuletzt abgehakte Satz ohne RIR fragt danach.
    let asksForRIR: Bool
    /// Der Satz, an dem das Training gerade steht (aktuelle Übung, nächster offener Satz).
    var isActive = false
    /// Die schwebende Leiste hakt diesen Satz ab; die Zeile zeigt dann keinen eigenen Haken.
    var isCheckedInDock = false

    private var kind: ExerciseKind {
        entry.exercise?.kind ?? .weightReps
    }

    private var tracksRIR: Bool {
        kind != .cardio && kind != .duration
    }

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            HStack(alignment: .top, spacing: GravitySpacing.xSmall) {
                SetTypeBadge(type: group.type, number: number, isCompleted: group.isCompleted, isNext: isNext) { type in
                    editor.setType(type, for: group)
                } onDelete: {
                    editor.delete(group)
                }
                VStack(spacing: GravitySpacing.xSmall) {
                    ForEach(group.sets) { set in
                        sideInputs(for: set)
                    }
                }
                if isCheckedInDock {
                    Color.clear
                        .frame(width: 44, height: 44)
                        .accessibilityHidden(true)
                } else {
                    checkButton
                }
            }
            details
        }
        .padding(isActive ? GravitySpacing.xSmall : 0)
        .background {
            if isActive {
                RoundedRectangle(cornerRadius: GravityRadius.icon, style: .continuous)
                    .fill(GravityColor.surfaceElevated.opacity(0.45))
            }
        }
        .padding(isActive ? -GravitySpacing.xSmall : 0)
        .animation(.snappy, value: group.isCompleted)
        .animation(.snappy, value: isCheckedInDock)
    }

    private func sideInputs(for set: SetEntry) -> some View {
        HStack(spacing: GravitySpacing.xxSmall) {
            if set.participant == .partner {
                Text(String((editor.partnerName ?? "P").prefix(1)).uppercased())
                    .font(.caption.weight(.bold))
                    .foregroundStyle(GravityColor.body)
                    .frame(width: 14)
                    .accessibilityLabel(Text("Partner \(editor.partnerName ?? "")"))
            } else if set.side != .both {
                Text(set.side == .left ? "L" : "R")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(GravityColor.textSecondary)
                    .frame(width: 14)
                    .accessibilityLabel(set.side.displayName)
            }
            SetInputs(
                kind: kind,
                values: set.values,
                placeholder: editor.placeholder(for: set, in: entry),
                weightStep: entry.exercise?.weightStep(for: entry.variant) ?? 2.5,
                isCompleted: group.isCompleted
            ) { change in
                editor.update(set, change)
            }
        }
    }

    private var checkButton: some View {
        Button {
            editor.toggleCompletion(of: group, in: entry)
        } label: {
            Image(systemName: "checkmark")
                .font(.body.weight(.bold))
                .foregroundStyle(checkForeground)
                .frame(width: 44, height: 44)
                .background {
                    Circle().fill(group.isCompleted ? AnyShapeStyle(TintShapeStyle.tint) : AnyShapeStyle(Color.clear))
                }
                .overlay {
                    Circle().strokeBorder(
                        isNext ? AnyShapeStyle(TintShapeStyle.tint) : AnyShapeStyle(GravityColor.muted),
                        lineWidth: group.isCompleted ? 0 : 1.5
                    )
                }
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(group.isCompleted ? "Satz wieder öffnen" : "Satz abhaken")
    }

    private var checkForeground: AnyShapeStyle {
        if group.isCompleted { return AnyShapeStyle(Color.white) }
        return isNext ? AnyShapeStyle(TintShapeStyle.tint) : AnyShapeStyle(GravityColor.textTertiary)
    }

    @ViewBuilder private var details: some View {
        if isNext {
            suggestionChips
        }
        if group.isCompleted && tracksRIR {
            if asksForRIR || group.sets.first?.rir != nil {
                RIRPicker(value: group.sets.first?.rir) { rir in
                    for set in group.sets {
                        editor.update(set) { $0.rir = rir }
                    }
                }
                .padding(.leading, 44)
                .opacity(asksForRIR ? 1 : 0.7)
            }
        }
    }

    @ViewBuilder private var suggestionChips: some View {
        let suggestions = editor.suggestions(for: group, in: entry)
        if !suggestions.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: GravitySpacing.xSmall) {
                    ForEach(suggestions, id: \.self) { suggestion in
                        SuggestionChip(SetText.chipTitle(suggestion, kind: kind), systemImage: SetText.chipIcon(suggestion)) {
                            editor.apply(suggestion.values, to: group)
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .contentMargins(.leading, 44, for: .scrollContent)
            // Vorschläge sind Eingabehilfen, keine Hauptaktion: neutral statt in der Akzentfarbe.
            .tint(GravityColor.textPrimary)
        }
    }
}

/// Satznummer bzw. Satztyp (WO-07) als Kreis. Tipp öffnet die Auswahl des Satztyps.
struct SetTypeBadge: View {
    let type: SetType
    let number: Int
    let isCompleted: Bool
    let isNext: Bool
    let onSelect: @MainActor (SetType) -> Void
    let onDelete: @MainActor () -> Void

    var body: some View {
        Menu {
            Picker("Satztyp", selection: Binding { type } set: { onSelect($0) }) {
                ForEach(SetType.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            Button("Satz löschen", systemImage: "trash", role: .destructive, action: onDelete)
        } label: {
            Text(type.badge ?? "\(number)")
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(type == .working ? (isNext ? GravityColor.textPrimary : GravityColor.textSecondary) : type.tint)
                .frame(width: 36, height: 44)
                .background {
                    Circle()
                        .strokeBorder(isNext ? GravityColor.textSecondary : GravityColor.muted, lineWidth: 1.5)
                        .frame(width: 36, height: 36)
                        .opacity(isCompleted ? 0 : 1)
                }
        }
        .accessibilityLabel(Text("\(type.displayName) \(number)"))
    }
}
