import DesignSystem
import Domain
import Persistence
import ProgressionEngine
import SwiftUI
import WorkoutSession

/// Ein Satz im Training: Nummer bzw. Satztyp, Werte, Abhaken (WO-03 bis WO-08).
///
/// Der nächste offene Satz bekommt Vorschläge, der gerade abgehakte die RIR-Auswahl.
/// Jeder Satz, auch der aktuelle, wird rechts in seiner Zeile abgehakt; die schwebende Leiste hat keinen Haken.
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

    @State private var keypadStart: SetField?
    @AppStorage(WorkoutPreferences.setInputModeKey) private var inputMode = SetInputMode.keypad
    @AppStorage(WorkoutPreferences.showsSetComparisonKey) private var showsComparison = true
    @State private var isHolding = false

    private var kind: ExerciseKind {
        entry.exercise?.kind ?? .weightReps
    }

    private var tracksRIR: Bool {
        kind != .cardio && kind != .duration
    }

    /// Ziffernblock gibt es für Gewicht und Wdh.; Cardio und Zeit behalten ihre eigene Eingabe.
    private var usesKeypad: Bool {
        tracksRIR
    }

    var body: some View {
        if group.type == .warmup && group.isCompleted {
            // Erledigte Aufwärmsätze schrumpfen auf eine kleine Zeile (Variante 9A).
            CompactWarmupRow(text: summary) {
                editor.toggleCompletion(of: group, in: entry)
            }
        } else {
            fullRow
        }
    }

    /// „40 kg × 10“ bzw. bei einseitigen Übungen beide Seiten.
    private var summary: String {
        group.userSets
            .map { SetValuesFormat.describe($0.values, kind: kind, includesRIR: false) }
            .joined(separator: " · ")
    }

    private var fullRow: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            HStack(alignment: .top, spacing: GravitySpacing.xSmall) {
                SetTypeBadge(type: group.type, number: number, isCompleted: group.isCompleted, isNext: isNext, isActive: isActive) { type in
                    editor.setType(type, for: group)
                } onDelete: {
                    editor.delete(group)
                }
                if let pair = group.unilateralPair, UnilateralSetInputs.fits(kind, left: pair.left, right: pair.right) {
                    UnilateralSetInputs(
                        editor: editor,
                        entry: entry,
                        kind: kind,
                        left: pair.left,
                        right: pair.right,
                        isCompleted: group.isCompleted,
                        isCurrent: isActive,
                        onTapField: keypadAction(for: pair.left)
                    )
                } else {
                    VStack(spacing: GravitySpacing.xSmall) {
                        ForEach(group.sets) { set in
                            sideInputs(for: set)
                        }
                    }
                }
                checkButton
            }
            details
        }
        .sheet(item: $keypadStart) { field in
            SetKeypadSheet(editor: editor, entry: entry, order: group.order, startField: field)
        }
        // Nach der Pause öffnet sich hier die Eingabe, wenn dieser Satz als Nächstes dran ist.
        .onChange(of: editor.inputRequest) { _, request in
            guard let request, request.entryID == entry.id, request.order == group.order,
                  usesKeypad, !group.isCompleted, keypadStart == nil else { return }
            keypadStart = .load
        }
        .fullScreenCover(isPresented: $isHolding) {
            HoldTimerView(
                title: entry.exercise?.name ?? "",
                target: editor.holdTarget(for: group, in: entry)
            ) { seconds in
                editor.completeHold(group, seconds: seconds, in: entry)
            }
        }
        // Kein Kasten um den aktuellen Satz: Er ist wie die grünen erledigten Sätze an Nummer und Feldern
        // erkennbar (weiß gefüllte Nummer, weiße Kontur).
        .animation(.snappy, value: isActive)
        .animation(.snappy, value: group.isCompleted)
        .animation(.snappy, value: asksForRIR)
    }

    private func sideInputs(for set: SetEntry) -> some View {
        HStack(spacing: GravitySpacing.xxSmall) {
            if set.participant == .partner {
                Text(String((editor.partnerName ?? "P").prefix(1)).uppercased())
                    .font(.gravity(.caption, weight: .bold))
                    .foregroundStyle(GravityColor.body)
                    .frame(width: 14)
                    .accessibilityLabel(Text("Partner \(editor.partnerName ?? "")"))
            } else if set.side != .both {
                Text(set.side == .left ? "L" : "R")
                    .font(.gravity(.caption, weight: .bold))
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
                isCurrent: isActive,
                isPerHand: set.participant == .user && editor.isWeightPerHand(entry),
                weights: editor.availableWeights(for: entry),
                onTapField: keypadAction(for: set),
                onHoldTimer: holdTimerAction(for: set)
            ) { change in
                editor.update(set, change)
            }
        }
    }

    /// Ein Tipp öffnet auf Jonathans Felder den Ziffernblock; Partnerwerte bekommen das einfache Ziffernfeld.
    private func keypadAction(for set: SetEntry) -> (@MainActor (SetField) -> Void)? {
        guard usesKeypad, set.participant == .user else { return nil }
        return { field in keypadStart = field }
    }

    /// Halte-Timer nur im laufenden Training, für Jonathans offenen Satz einer Zeit-Übung (CA-02).
    private func holdTimerAction(for set: SetEntry) -> (@MainActor () -> Void)? {
        guard kind == .duration, editor.mode == .live, set.participant == .user, !group.isCompleted else { return nil }
        return { isHolding = true }
    }

    /// Tipp hakt ab; langes Drücken bietet Dropset und Teilwiederholungen an (nur bei Kraftübungen).
    @ViewBuilder private var checkButton: some View {
        if tracksRIR && group.type != .warmup {
            Menu {
                Button("Dropset anhängen (−20 %)", systemImage: "arrow.down.right") {
                    editor.addDropSet(after: group, in: entry)
                }
                Picker(selection: Binding { partialReps ?? 0 } set: { editor.setPartialReps($0, for: group) }) {
                    Text("Keine").tag(0)
                    ForEach(1...5, id: \.self) { Text("+\($0)").tag($0) }
                } label: {
                    Label("Teil-Wdh.", systemImage: "plus.forwardslash.minus")
                }
                .pickerStyle(.menu)
                if kind.isCalisthenics {
                    Divider()
                    SetTechniqueMenuItems(editor: editor, group: group)
                }
            } label: {
                checkLabel
            } primaryAction: {
                editor.toggleCompletion(of: group, in: entry)
            }
            .accessibilityLabel(group.isCompleted ? "Satz wieder öffnen" : "Satz abhaken")
            .accessibilityHint(Text(kind.isCalisthenics
                    ? "Lang drücken für Dropset, Teilwiederholungen, Kipping und Griff"
                    : "Lang drücken für Dropset und Teilwiederholungen"))
        } else {
            plainCheckButton
        }
    }

    private var partialReps: Int? {
        group.userSets.first?.partialReps
    }

    private var plainCheckButton: some View {
        Button {
            editor.toggleCompletion(of: group, in: entry)
        } label: {
            checkLabel
        }
        .buttonStyle(.plain)
        .accessibilityLabel(group.isCompleted ? "Satz wieder öffnen" : "Satz abhaken")
    }

    private var checkLabel: some View {
        Group {
            Image(systemName: "checkmark")
                .font(.gravity(.body, weight: .bold))
                .foregroundStyle(checkForeground)
                .frame(width: 44, height: 44)
                .background {
                    // Erledigt = grün wie bei Bevel; offen nur eine Kontur, die Akzentfarbe bleibt der Fertigstellen-Aktion.
                    Circle().fill(group.isCompleted ? GravityColor.Status.success : Color.clear)
                }
                .overlay {
                    // Der aktuelle Satz hat wie seine Felder eine weiße Kontur, damit man den Haken sofort findet.
                    Circle().strokeBorder(
                        checkBorder,
                        lineWidth: group.isCompleted ? 0 : (isActive ? 2 : 1.5)
                    )
                }
                .contentShape(.circle)
        }
    }

    private var checkBorder: Color {
        if isActive { return GravityColor.textPrimary }
        return isNext ? GravityColor.Action.secondary : GravityColor.Data.comparison
    }

    private var checkForeground: AnyShapeStyle {
        if group.isCompleted { return AnyShapeStyle(Color.white) }
        return isNext ? AnyShapeStyle(GravityColor.textPrimary) : AnyShapeStyle(GravityColor.textTertiary)
    }

    @ViewBuilder private var details: some View {
        if isActive, showsComparison, let last = editor.lastValues(for: group, in: entry) {
            // Bewusst leise: eine graue Zeile, nur die Differenz farbig (Variante 6C, Training nicht überladen).
            SetComparisonLabel(
                last: SetValuesFormat.describe(last, kind: kind, includesRIR: false),
                comparison: editor.comparison(for: group, in: entry)
            )
                .padding(.leading, 44)
                .transition(.opacity)
        }
        if let unavailable = editor.unavailableWeight(in: group, of: entry) {
            UnavailableWeightHint(unavailable: unavailable) { weight in
                editor.replaceWeight(in: group, of: entry, with: weight)
            }
            .padding(.leading, 44)
        }
        if group.isCompleted, let pair = group.unilateralPair,
           let difference = SideDifference.between(left: pair.left.values, right: pair.right.values, kind: kind) {
            SideDifferenceChip(difference: difference)
                .padding(.leading, 44)
        }
        if let partialReps {
            Button {
                editor.setPartialReps(nil, for: group)
            } label: {
                HStack(spacing: 4) {
                    Text("+\(partialReps) Teil-Wdh.")
                    Image(systemName: "xmark")
                        .font(.gravity(.caption2, weight: .bold))
                }
                    .font(.gravity(.footnote, weight: .semibold).monospacedDigit())
                    .foregroundStyle(GravityColor.textSecondary)
                    .padding(.horizontal, GravitySpacing.small)
                    .padding(.vertical, 5)
                    .outlineBackground(.capsule)
            }
            .buttonStyle(.plain)
            .padding(.leading, 44)
            .accessibilityLabel(Text("\(partialReps) Teilwiederholungen, entfernen"))
        }
        if kind.isCalisthenics {
            SetTechniqueChips(editor: editor, entry: entry, group: group)
                .padding(.leading, 44)
        }
        if isActive, let plates = editor.plateLoad(for: entry, weight: editor.nextValues(in: entry)?.weight) {
            // Was auf die Stange kommt, als Grafik direkt unter dem aktuellen Satz (WO-05).
            PlateStackView(platesPerSide: plates.platesPerSide)
                .padding(.leading, 44)
                .transition(.opacity)
        }
        if isNext {
            if isActive && inputMode == .quickButtons && tracksRIR {
                // Schnellknöpfe statt Chips: ein Tipp trägt ein und hakt ab (WO-30).
                if let offer = progressionOffer {
                    offerChip(offer)
                        .padding(.leading, 44)
                }
                QuickSetButtons(editor: editor, entry: entry, group: group)
                    .padding(.leading, 44)
            } else {
                suggestionChips
            }
        }
        if group.isCompleted && tracksRIR {
            if asksForRIR {
                // Direkt nach dem Abhaken groß fragen; ältere Sätze zeigen die RIR nur als kleine Kapsel.
                RIRPicker(value: group.sets.first?.rir, onSelect: setRIR)
                    .padding(.leading, 48)
                    .transition(.opacity)
            } else if let rir = group.sets.first?.rir {
                RIRChip(value: rir, onSelect: setRIR)
                    .padding(.leading, 44)
            }
        }
    }

    /// Angebot für ein neues Gewicht, nur in der Zeile des ersten Arbeitssatzes.
    private var progressionOffer: ProgressionOffer? {
        guard !group.isCompleted, group.type != .warmup,
              entry.setGroups.first(where: { $0.type != .warmup })?.order == group.order else { return nil }
        return editor.progressionOffer(for: entry)
    }

    /// Neues Gewicht als Vorschlags-Chip (WO-18): übernehmen per Tipp, ausblenden per langem Druck.
    private func offerChip(_ offer: ProgressionOffer) -> some View {
        ProgressionOfferChip(offer: offer) {
            editor.acceptProgressionOffer(offer, for: entry)
        } onDecline: {
            editor.declineProgressionOffer(for: entry)
        }
    }

    private func setRIR(_ rir: Int?) {
        for set in group.sets {
            editor.update(set) { $0.rir = rir }
        }
    }

    /// Nur der beste Vorschlag als ein Chip (Variante 5A): das Angebot für ein neues Gewicht, sonst der erste
    /// Vorschlag (letztes Mal, wie vorher, + Gewicht, +1 Wdh.).
    @ViewBuilder private var suggestionChips: some View {
        if let offer = progressionOffer {
            offerChip(offer)
                .padding(.leading, 44)
        } else if let suggestion = editor.suggestions(for: group, in: entry).first {
            SuggestionChip(SetText.chipTitle(suggestion, kind: kind), systemImage: SetText.chipIcon(suggestion)) {
                editor.apply(suggestion.values, to: group)
            }
            .padding(.leading, 44)
            // Vorschläge sind Eingabehilfen, keine Hauptaktion: neutral statt in der Akzentfarbe.
            .tint(GravityColor.textPrimary)
        }
    }
}

/// Erledigter Aufwärmsatz als kleine Zeile: Flamme, Werte in Grün, kleiner Haken zum Wieder-Öffnen.
struct CompactWarmupRow: View {
    let text: String
    let onReopen: @MainActor () -> Void

    var body: some View {
        HStack(spacing: GravitySpacing.xSmall) {
            Image(systemName: "flame.fill")
                .font(.gravity(.caption, weight: .bold))
                .foregroundStyle(SetType.warmup.tint)
                .frame(width: 36)
                .accessibilityHidden(true)
            Text(text)
                .font(.gravity(.subheadline, weight: .semibold).monospacedDigit())
                .foregroundStyle(GravityColor.Status.success)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onReopen) {
                Image(systemName: "checkmark")
                    .font(.gravity(.caption, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(GravityColor.Status.success.opacity(0.8), in: .circle)
                    .frame(width: 44, height: 36)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Aufwärmsatz wieder öffnen")
        }
        .opacity(0.85)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Aufwärmsatz \(text), erledigt"))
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
                .font(.gravity(.subheadline, weight: .bold).monospacedDigit())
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
                .font(.gravity(.footnote, weight: .semibold).monospacedDigit())
                .foregroundStyle(GravityColor.textSecondary)
                .padding(.horizontal, GravitySpacing.small)
                .padding(.vertical, 5)
                .outlineBackground(.capsule)
        }
        .accessibilityLabel(Text("RIR \(value), ändern"))
    }
}

/// Leiser Vergleich zum letzten Mal unter dem aktuellen Satz (WO-31, Variante 6C):
/// „Letztes Mal 80 kg × 8 · +2,5 kg“. Nur die Differenz ist farbig, grün bei Fortschritt.
struct SetComparisonLabel: View {
    let last: String
    let comparison: SetComparison?

    var body: some View {
        HStack(spacing: 5) {
            Text("Letztes Mal \(last)")
                .foregroundStyle(GravityColor.textTertiary)
            if let comparison {
                Text(verbatim: "·")
                    .foregroundStyle(GravityColor.textTertiary)
                    .accessibilityHidden(true)
                Text(SetText.delta(comparison))
                    .foregroundStyle(comparison.isProgress ? GravityColor.Status.success : GravityColor.textSecondary)
            }
        }
        .font(.gravity(.caption, weight: .medium).monospacedDigit())
        .lineLimit(1)
    }
}
