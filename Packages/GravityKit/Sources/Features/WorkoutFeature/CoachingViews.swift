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
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            if editor.needsCalibration(entry) {
                calibration
            } else if hasOpenWorkingSets, let suggestion = editor.overloadSuggestion(for: entry), !suggestion.changesWeight {
                // Ein neues Gewicht steht als Angebot direkt am Satz (`ProgressionOfferRow`), nicht hier.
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
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                Text(suggestion.explanation)
                    .font(.gravity(.caption))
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
                .font(.gravity(.footnote, weight: .medium))
                .foregroundStyle(GravityColor.strength)
        case .done(let weight):
            Label("Startgewicht gefunden: \(GravityFormat.weight(weight))", systemImage: "checkmark.circle")
                .font(.gravity(.footnote, weight: .medium))
                .foregroundStyle(GravityColor.recovery)
        case nil:
            Label("Neu hier: leicht starten und nach jedem Satz den RIR angeben, dann schlägt Gravity das nächste Gewicht vor.", systemImage: "scope")
                .font(.gravity(.footnote))
                .foregroundStyle(GravityColor.textSecondary)
        }
    }

    private var hasOpenWorkingSets: Bool {
        entry.setGroups.contains { !$0.isCompleted && $0.type != .warmup }
    }
}

/// Angebot am ersten Arbeitssatz als erster Vorschlags-Chip: „↗ Heute 82,5 kg?“ (WO-18).
///
/// Bewusst nur ein Chip in der vorhandenen Vorschlagszeile, keine eigene Karte: Der Trainings-Screen soll
/// nicht voller werden. Ein Tipp trägt das Gewicht in alle offenen Arbeitssätze ein, lange drücken blendet
/// es aus. Nach dem ersten Arbeitssatz verschwindet es von selbst.
struct ProgressionOfferChip: View {
    let offer: ProgressionOffer
    let onAccept: @MainActor () -> Void
    let onDecline: @MainActor () -> Void

    var body: some View {
        SuggestionChip(title, systemImage: offer.direction == .heavier ? "arrow.up.right" : "arrow.down.right", action: onAccept)
            .contextMenu {
                Button("Vorschlag ausblenden", systemImage: "xmark", action: onDecline)
            }
            .accessibilityLabel(Text(title))
            .accessibilityHint(Text("\(reason). Tippen übernimmt das Gewicht für alle offenen Sätze."))
    }

    private var title: String {
        String(localized: "Heute \(GravityFormat.weight(offer.weight))?")
    }

    private var reason: String {
        switch offer.direction {
        case .heavier:
            String(localized: "Letztes Mal \(GravityFormat.weight(offer.previousWeight)) × \(offer.targetReps) geschafft")
        case .lighter:
            String(localized: "Zweimal das Ziel verfehlt, einen Schritt leichter")
        }
    }
}

/// Aktive Schmerznotiz bei einer betroffenen Übung (BO-06).
private struct PainHint: View {
    let note: PainNote

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text("Schmerz: \(note.locationName) (Stärke \(note.severity)/5)")
                    .font(.gravity(.footnote, weight: .semibold))
                if !note.text.isEmpty {
                    Text(note.text)
                        .font(.gravity(.caption))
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
                        .font(.gravity(size: 44, weight: .bold).monospacedDigit())
                    Text("Stange \(GravityFormat.weight(calculator.barWeight)) + je Seite \(sideText)")
                        .font(.gravity(.footnote))
                        .foregroundStyle(GravityColor.textSecondary)
                }
                plateButtons
                if !plates.isEmpty {
                    Button("Zurücksetzen", systemImage: "arrow.uturn.backward") { plates = [] }
                        .font(.gravity(.subheadline))
                }
                Spacer()
            }
            .padding(GravitySpacing.screenHorizontal)
            .background(GravityColor.background)
            .navigationTitle("Platten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbarItem("Abbrechen") { dismiss() }
                ConfirmToolbarItem("Übernehmen", isEnabled: targetGroup != nil, action: apply)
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
                            .font(.gravity(.headline).monospacedDigit())
                        Text(used > 0 ? "×\(used)" : " ")
                            .font(.gravity(.caption2))
                    }
                    .frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.gravityOutline)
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
