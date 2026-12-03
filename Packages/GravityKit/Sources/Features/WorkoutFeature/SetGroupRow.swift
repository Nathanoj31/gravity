import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

/// Ein Satz im Training: Satztyp, Eingaben, „letztes Mal“, RIR, Vorschläge und Abhaken (WO-03 bis WO-08).
struct SetGroupRow: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise
    let group: SetGroup
    /// Laufende Nummer der Arbeitssätze, für das Abzeichen.
    let number: Int
    /// Der nächste offene Satz bekommt Vorschläge und RIR-Auswahl.
    let isNext: Bool

    private var kind: ExerciseKind {
        entry.exercise?.kind ?? .weightReps
    }

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            HStack(alignment: .top, spacing: GravitySpacing.xSmall) {
                SetTypeBadge(type: group.type, number: number) { type in
                    editor.setType(type, for: group)
                } onDelete: {
                    editor.delete(group)
                }
                VStack(spacing: GravitySpacing.xSmall) {
                    ForEach(group.sets) { set in
                        sideInputs(for: set)
                    }
                }
                checkButton
            }
            details
        }
        .padding(.vertical, GravitySpacing.xxSmall)
        .opacity(group.isCompleted ? 0.75 : 1)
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
                weightStep: entry.exercise?.weightStep(for: entry.variant) ?? 2.5
            ) { change in
                editor.update(set, change)
            }
        }
    }

    private var checkButton: some View {
        Button {
            editor.toggleCompletion(of: group, in: entry)
        } label: {
            Image(systemName: group.isCompleted ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(group.isCompleted ? AnyShapeStyle(TintShapeStyle.tint) : AnyShapeStyle(GravityColor.textTertiary))
                .frame(width: 40, height: 36)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(group.isCompleted ? "Satz wieder öffnen" : "Satz abhaken")
    }

    @ViewBuilder private var details: some View {
        let index = entry.setGroups.firstIndex { $0.order == group.order } ?? 0
        let side = group.sets.first?.side ?? .both
        if let last = editor.lastPerformance(for: entry).values(at: index, side: side) {
            Text("Letztes Mal: \(SetText.describe(last, kind: kind))")
                .font(.caption)
                .foregroundStyle(GravityColor.textTertiary)
                .padding(.leading, 40)
        }
        if (isNext || group.isCompleted) && kind != .cardio && kind != .duration {
            RIRPicker(value: group.sets.first?.rir) { rir in
                for set in group.sets {
                    editor.update(set) { $0.rir = rir }
                }
            }
            .padding(.leading, 40)
        }
        if isNext {
            suggestionChips
        }
    }

    private var suggestionChips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: GravitySpacing.xSmall) {
                ForEach(editor.suggestions(for: group, in: entry), id: \.self) { suggestion in
                    SuggestionChip(SetText.chipTitle(suggestion, kind: kind), systemImage: SetText.chipIcon(suggestion)) {
                        editor.apply(suggestion.values, to: group)
                    }
                }
            }
            .padding(.leading, 40)
        }
        .scrollIndicators(.hidden)
    }
}

/// Satznummer bzw. Satztyp (WO-07). Tipp öffnet die Auswahl des Satztyps.
struct SetTypeBadge: View {
    let type: SetType
    let number: Int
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
                .font(.footnote.weight(.bold).monospacedDigit())
                .foregroundStyle(type.tint)
                .frame(width: 32, height: 36)
                .background(GravityColor.surfaceElevated, in: .rect(cornerRadius: GravityRadius.icon, style: .continuous))
        }
        .accessibilityLabel(Text("\(type.displayName) \(number)"))
    }
}
