import DesignSystem
import Domain
import Persistence
import ProgressionEngine
import SwiftUI
import WorkoutSession

/// Hinweise im Training (WO-16, WO-18): Schmerznotizen, Overload-Vorschlag und Kalibrierung neuer Geräte.
struct CoachingHints: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            ForEach(editor.activePainNotes(for: entry)) { note in
                PainHint(note: note)
            }
            if entry.skippedBecauseBusy {
                Label("Nach hinten geschoben, Gerät war belegt", systemImage: "clock.arrow.2.circlepath")
                    .font(.footnote)
                    .foregroundStyle(GravityColor.textSecondary)
            }
            if editor.needsCalibration(entry) {
                calibration
            } else if hasOpenWorkingSets, let suggestion = editor.overloadSuggestion(for: entry) {
                overload(suggestion)
            }
        }
    }

    /// Tagesziel als ruhige Zeile. Die Werte stehen schon grau im nächsten Satz, Abhaken übernimmt sie.
    private func overload(_ suggestion: OverloadSuggestion) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xSmall) {
            Image(systemName: "scope")
                .foregroundStyle(GravityColor.textSecondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("Ziel heute: \(GravityFormat.weight(suggestion.weight)) × \(suggestion.reps)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                Text(suggestion.explanation)
                    .font(.caption)
                    .foregroundStyle(GravityColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var calibration: some View {
        switch editor.calibrationStep(for: entry) {
        case .tryWeight(let weight):
            Label("Kalibrierung: nächster Test-Satz mit \(GravityFormat.weight(weight))", systemImage: "scope")
                .font(.footnote.weight(.medium))
                .foregroundStyle(GravityColor.strength)
        case .done(let weight):
            Label("Startgewicht gefunden: \(GravityFormat.weight(weight))", systemImage: "checkmark.circle")
                .font(.footnote.weight(.medium))
                .foregroundStyle(GravityColor.recovery)
        case nil:
            Label("Neu hier: leicht starten und nach jedem Satz den RIR angeben, dann schlägt Gravity das nächste Gewicht vor.", systemImage: "scope")
                .font(.footnote)
                .foregroundStyle(GravityColor.textSecondary)
        }
    }

    private var hasOpenWorkingSets: Bool {
        entry.setGroups.contains { !$0.isCompleted && $0.type != .warmup }
    }
}

/// Aktive Schmerznotiz bei einer betroffenen Übung (BO-06).
private struct PainHint: View {
    let note: PainNote

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text("Schmerz: \(note.locationName) (Stärke \(note.severity)/5)")
                    .font(.footnote.weight(.semibold))
                if !note.text.isEmpty {
                    Text(note.text)
                        .font(.caption)
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
        } icon: {
            Image(systemName: "bandage.fill")
        }
        .foregroundStyle(GravityColor.warning)
    }
}

extension OverloadSuggestion {
    var explanation: String {
        switch self {
        case .increaseWeight: String(localized: "Letztes Mal oben im Bereich: Gewicht rauf")
        case .addRep: String(localized: "Gleiches Gewicht, eine Wdh. mehr")
        case .hold: String(localized: "Letztes Mal verfehlt: Gewicht halten")
        case .decreaseWeight: String(localized: "Zweimal verfehlt: einen Schritt leichter")
        }
    }
}

/// Ersatzübung wählen (WO-14): hinterlegte Alternativen zuerst, dann gleiche primäre Muskeln.
struct ReplacementSheet: View {
    let entry: WorkoutExercise
    let candidates: [Exercise]
    let onPick: @MainActor (Exercise) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if candidates.isEmpty {
                    PanelEmptyState(
                        "Keine Ersatzübung",
                        message: "Hinterlege Alternativen in der Übung oder gib ihr primäre Muskeln.",
                        systemImage: "arrow.triangle.swap",
                        isFramed: false
                    )
                    .padding(GravitySpacing.screenHorizontal)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(GravityColor.background)
                } else {
                    GravityList {
                        ForEach(candidates) { exercise in
                            candidateRow(exercise)
                        }
                    }
                }
            }
            .navigationTitle("Ersatz für \(entry.exercise?.name ?? "")")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
            }
        }
        .gravitySheet()
    }

    private func candidateRow(_ exercise: Exercise) -> some View {
        Button {
            onPick(exercise)
            dismiss()
        } label: {
            HStack(spacing: GravitySpacing.small) {
                ExerciseThumbnail(equipment: exercise.equipment, kind: exercise.kind, region: exercise.primaryRegion, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise.name)
                        .foregroundStyle(GravityColor.textPrimary)
                    Text(exercise.muscles(.primary).map(\.displayName).sorted().joined(separator: ", "))
                        .font(.caption)
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// Platten-Eingabe und Plattenrechner (WO-05): Scheiben pro Seite antippen, Gesamtgewicht wird berechnet.
struct PlateSheet: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise
    let calculator: PlateCalculator

    @Environment(\.dismiss) private var dismiss
    @State private var plates: [Double] = []

    private var load: PlateLoad {
        PlateLoad(barWeight: calculator.barWeight, platesPerSide: plates)
    }

    private var targetGroup: SetGroup? {
        entry.setGroups.first { !$0.isCompleted && $0.type != .warmup } ?? entry.setGroups.first { !$0.isCompleted }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: GravitySpacing.large) {
                VStack(spacing: GravitySpacing.xSmall) {
                    Text(GravityFormat.weight(load.total))
                        .font(.system(size: 44, weight: .bold).monospacedDigit())
                    Text("Stange \(GravityFormat.weight(calculator.barWeight)) + je Seite \(sideText)")
                        .font(.footnote)
                        .foregroundStyle(GravityColor.textSecondary)
                }
                plateButtons
                if !plates.isEmpty {
                    Button("Zurücksetzen", systemImage: "arrow.uturn.backward") { plates = [] }
                        .font(.subheadline)
                }
                Spacer()
            }
            .padding(GravitySpacing.screenHorizontal)
            .background(GravityColor.background)
            .navigationTitle("Platten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Übernehmen", action: apply)
                        .disabled(targetGroup == nil)
                }
            }
            .onAppear {
                let first = targetGroup?.sets.first
                let weight = first?.weight ?? first.flatMap { editor.placeholder(for: $0, in: entry)?.weight }
                plates = weight.map { calculator.load(for: $0).platesPerSide } ?? []
            }
        }
        .presentationDetents([.medium, .large])
        .gravitySheet()
    }

    private var sideText: String {
        plates.isEmpty ? String(localized: "nichts") : plates.map { GravityFormat.number($0) }.joined(separator: " + ")
    }

    private var plateButtons: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: GravitySpacing.small)], spacing: GravitySpacing.small) {
            ForEach(calculator.inventory, id: \.weight) { stock in
                let used = plates.count { $0 == stock.weight }
                Button {
                    plates.append(stock.weight)
                } label: {
                    VStack(spacing: 2) {
                        Text(GravityFormat.number(stock.weight))
                            .font(.headline.monospacedDigit())
                        Text(used > 0 ? "×\(used)" : " ")
                            .font(.caption2)
                    }
                    .frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.roundedRectangle(radius: GravityRadius.quickAccess))
                .disabled(used >= stock.pairs)
                .contextMenu {
                    if used > 0 {
                        Button("Eine entfernen", systemImage: "minus") {
                            if let index = plates.lastIndex(of: stock.weight) {
                                plates.remove(at: index)
                            }
                        }
                    }
                }
            }
        }
    }

    private func apply() {
        guard let group = targetGroup else { return }
        let total = load.total
        for set in group.sets {
            editor.update(set) { $0.weight = total }
        }
        dismiss()
    }
}
