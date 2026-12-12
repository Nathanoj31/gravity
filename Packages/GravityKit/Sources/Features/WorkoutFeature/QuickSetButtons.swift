import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

/// Satz-Eingabe „Schnellknöpfe“ (WO-30): drei große Knöpfe unter dem aktuellen Satz, die ihn mit einem Tipp
/// eintragen und abhaken. Links, was grau angezeigt wird (vorheriger Satz, Tagesziel, letztes Mal), daneben
/// eine Wdh. mehr und ein Gewichtsschritt mehr. Für Ausnahmen bleibt der Tipp auf die Werte (Ziffernblock).
///
/// Neutral gehalten: Die Akzentfarbe bleibt der Fertigstellen-Aktion vorbehalten.
struct QuickSetButtons: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise
    let group: SetGroup

    private var kind: ExerciseKind {
        entry.exercise?.kind ?? .weightReps
    }

    var body: some View {
        let items = options
        if !items.isEmpty {
            HStack(spacing: GravitySpacing.xSmall) {
                ForEach(items) { option in
                    Button {
                        editor.complete(group, in: entry, with: option.values)
                    } label: {
                        VStack(spacing: 2) {
                            Text(option.title)
                                .font(.gravity(.headline))
                                .foregroundStyle(GravityColor.textPrimary)
                            Text(option.detail)
                                .font(.gravity(.caption, weight: .medium).monospacedDigit())
                                .foregroundStyle(GravityColor.textSecondary)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .padding(.horizontal, GravitySpacing.xxSmall)
                        .background(GravityColor.surfaceElevated, in: .rect(cornerRadius: 14, style: .continuous))
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("\(option.title), \(option.detail), abhaken"))
                }
            }
        }
    }

    /// „Wie angezeigt“, „+1 Wdh.“ und „+ Gewicht“, jeweils nur, wenn es dafür Werte gibt.
    private var options: [QuickSetOption] {
        var result: [QuickSetOption] = []
        if let shown = editor.nextValues(in: entry), !shown.isEmpty(for: kind) {
            result.append(QuickSetOption(id: "shown", title: String(localized: "Wie angezeigt"), values: nil, detail: describe(shown)))
        }
        let suggestions = editor.suggestions(for: group, in: entry)
        if let addRep = suggestions.first(where: { $0.kind == .addRep }) {
            let title = String(localized: "+1 Wdh.")
            result.append(QuickSetOption(id: "rep", title: title, values: addRep.values, detail: describe(addRep.values)))
        }
        if let addWeight = suggestions.first(where: \.isAddWeight) {
            let title = SetText.chipTitle(addWeight, kind: kind)
            result.append(QuickSetOption(id: "weight", title: title, values: addWeight.values, detail: describe(addWeight.values)))
        }
        return result
    }

    private func describe(_ values: SetValues) -> String {
        SetValuesFormat.describe(values, kind: kind, includesRIR: false)
    }
}

/// Ein Schnellknopf: Titel, die Werte, die er einträgt, und die Werte als Text darunter.
private struct QuickSetOption: Identifiable {
    let id: String
    let title: String
    /// `nil` = so abhaken, wie es angezeigt wird.
    let values: SetValues?
    let detail: String
}

extension SetSuggestion {
    /// Chip „+ Gewicht“ (ein Gewichtsschritt mehr).
    var isAddWeight: Bool {
        if case .addWeight = kind { return true }
        return false
    }
}
