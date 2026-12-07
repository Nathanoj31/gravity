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
    /// Der zuletzt abgehakte Satz zeigt die große RIR-Auswahl, die übrigen nur eine kleine Kapsel.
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
                SetTypeBadge(type: group.type, number: number, isCompleted: group.isCompleted, isNext: isNext, isActive: isActive) { type in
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
        // Kein Kasten um den aktuellen Satz: Er ist wie die grünen erledigten Sätze an Nummer und Feldern
        // erkennbar (weiß gefüllte Nummer, weiße Kontur).
        .animation(.snappy, value: isActive)
        .animation(.snappy, value: group.isCompleted)
        .animation(.snappy, value: isCheckedInDock)
        .animation(.snappy, value: asksForRIR)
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
                isCompleted: group.isCompleted,
                isCurrent: isActive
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
                    // Erledigt = grün wie bei Bevel; die Akzentfarbe bleibt dem Haken in der Satzleiste.
                    Circle().fill(group.isCompleted ? GravityColor.Status.success : Color.clear)
                }
                .overlay {
                    Circle().strokeBorder(
                        isNext ? GravityColor.Action.secondary : GravityColor.Data.comparison,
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
        return isNext ? AnyShapeStyle(GravityColor.textPrimary) : AnyShapeStyle(GravityColor.textTertiary)
    }

    @ViewBuilder private var details: some View {
        if isNext {
            suggestionChips
        }
        if group.isCompleted && tracksRIR {
            if asksForRIR {
                // Direkt nach dem Abhaken groß fragen; ältere Sätze zeigen die RIR nur als kleine Kapsel.
                RIRPicker(value: group.sets.first?.rir, onSelect: setRIR)
                    .padding(.leading, 44)
                    .transition(.opacity)
            } else if let rir = group.sets.first?.rir {
                RIRChip(value: rir, onSelect: setRIR)
                    .padding(.leading, 44)
            }
        }
    }

    private func setRIR(_ rir: Int?) {
        for set in group.sets {
            editor.update(set) { $0.rir = rir }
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
    /// Aktueller Satz: weiß gefüllt, analog zum grünen „erledigt“.
    var isActive = false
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
                .foregroundStyle(foreground)
                .frame(width: 36, height: 44)
                .background {
                    if isCompleted {
                        Circle()
                            .fill(GravityColor.Status.success.opacity(0.16))
                            .frame(width: 36, height: 36)
                    } else if isActive {
                        Circle()
                            .fill(GravityColor.textPrimary)
                            .frame(width: 36, height: 36)
                    } else {
                        Circle()
                            .strokeBorder(isNext ? GravityColor.textSecondary : GravityColor.muted, lineWidth: 1.5)
                            .frame(width: 36, height: 36)
                    }
                }
        }
        .accessibilityLabel(Text("\(type.displayName) \(number)"))
    }

    private var foreground: Color {
        if type != .working { return type.tint }
        if isCompleted { return GravityColor.Status.success }
        if isActive { return GravityColor.background }
        return isNext ? GravityColor.textPrimary : GravityColor.textSecondary
    }
}

/// Bereits eingetragene RIR eines abgehakten Satzes als kleine Kapsel; ein Tipp ändert sie.
struct RIRChip: View {
    let value: Int
    let onSelect: @MainActor (Int?) -> Void

    var body: some View {
        Menu {
            Picker("RIR", selection: Binding { value } set: { onSelect($0) }) {
                ForEach(RIRPicker.values, id: \.self) { option in
                    Text(option == 4 ? "4+" : "\(option)").tag(option)
                }
            }
            Button("RIR entfernen", systemImage: "xmark") { onSelect(nil) }
        } label: {
            Text("RIR \(value == 4 ? "4+" : "\(value)")")
                .font(.footnote.weight(.semibold).monospacedDigit())
                .foregroundStyle(GravityColor.textSecondary)
                .padding(.horizontal, GravitySpacing.small)
                .padding(.vertical, 5)
                .background(GravityColor.surfaceElevated, in: .capsule)
        }
        .accessibilityLabel(Text("RIR \(value), ändern"))
    }
}
