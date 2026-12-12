import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Aktionen einer Übungskarte im Plan-Builder, die der Builder selbst ausführt (Sheets, Dialoge).
enum PlanCardAction {
    case editTargets(PlanExercise)
    case addNote(PlanExercise)
    case editNote(ExerciseNote)
}

/// Übungskarte im Plan-Builder (PL-01, PL-05, EX-08). Eingeklappt (Variante 12B, 09.12.2026) zeigt sie nur
/// Bild, Name und die Kurzfassung der Sätze („3 × 8–10 · 60 kg“); ein Tipp klappt Ziele, Notizen und die
/// Satz-Tabelle mit Zielgewicht und Wiederholungen je Satz auf.
struct PlanExerciseCard: View {
    let entry: PlanExercise
    let index: Int
    let count: Int
    /// Ändert sich nach jeder Änderung im Builder, damit die Karte neu zeichnet.
    let revision: Int
    let repository: any PlanRepository
    /// Teil eines Supersatz-Blocks: dann trägt der Block die Fläche, die Karte zeichnet keine eigene.
    var isEmbedded = false
    /// Mit der folgenden Übung als Supersatz verbunden; `nil`, wenn es keine folgende gibt.
    var isLinkedWithNext: Bool?
    @Binding var isExpanded: Bool
    let onAction: @MainActor (PlanCardAction) -> Void
    let mutate: @MainActor (_ action: () throws -> Void) -> Void

    var body: some View {
        if isEmbedded {
            content
        } else {
            content
                .padding(GravitySpacing.medium)
                .panelSurface()
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            header
            if isExpanded {
                targetsAndNotes
                setTable
                Button {
                    mutate { try repository.addSet(to: entry) }
                } label: {
                    Label("Satz hinzufügen", systemImage: "plus")
                        .font(.gravity(.subheadline, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .foregroundStyle(GravityColor.textPrimary)
            }
        }
    }

    // MARK: Kopf

    private var header: some View {
        HStack(spacing: GravitySpacing.small) {
            Button {
                withAnimation(.snappy) { isExpanded.toggle() }
            } label: {
                HStack(spacing: GravitySpacing.small) {
                    ExerciseThumbnail(entry: entry, size: 46)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.exercise?.name ?? String(localized: "Gelöschte Übung"))
                            .font(.gravity(.headline))
                            .foregroundStyle(GravityColor.textPrimary)
                        Text(subtitle)
                            .font(.gravity(.subheadline))
                            .monospacedDigit()
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                    .lineLimit(1)
                    Spacer(minLength: GravitySpacing.xSmall)
                    if !isExpanded {
                        Image(systemName: "chevron.down")
                            .font(.gravity(.footnote, weight: .semibold))
                            .foregroundStyle(GravityColor.textTertiary)
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint(isExpanded ? "Zuklappen" : "Sätze und Ziele aufklappen")
            if isExpanded {
                restMenu
                actionsMenu
            }
        }
    }

    /// Eingeklappt die Satz-Kurzfassung mit Pause, aufgeklappt Gerät bzw. Equipment.
    private var subtitle: String {
        let equipment = entry.variant?.name ?? entry.exercise?.equipment.displayName ?? ""
        guard !isExpanded else { return equipment }
        var parts = [entry.setSummary]
        if let rest = entry.effectiveRestSeconds {
            parts.append(String(localized: "Pause \(GravityFormat.clock(TimeInterval(rest)))"))
        }
        return parts.joined(separator: " · ")
    }

    private var restMenu: some View {
        Menu {
            Picker("Pause", selection: restBinding) {
                Text("Standard der Übung").tag(Int?.none)
                ForEach(Self.restOptions, id: \.self) { seconds in
                    Text(GravityFormat.clock(TimeInterval(seconds))).tag(Int?.some(seconds))
                }
            }
        } label: {
            RoundIconLabel(systemImage: "timer", isActive: entry.restSeconds != nil)
        }
        .accessibilityLabel("Pause")
    }

    private var actionsMenu: some View {
        Menu {
            if let variants = entry.exercise?.activeVariants, !variants.isEmpty {
                Picker("Gerät", selection: variantBinding(variants)) {
                    Text("Ohne Gerät").tag(UUID?.none)
                    ForEach(variants) { variant in
                        Text(variant.name).tag(UUID?.some(variant.id))
                    }
                }
                .pickerStyle(.menu)
            }
            Button("Ziele bearbeiten", systemImage: "target") { onAction(.editTargets(entry)) }
            Button("Notiz hinzufügen", systemImage: "note.text.badge.plus") { onAction(.addNote(entry)) }
            if let isLinkedWithNext {
                Button(
                    isLinkedWithNext ? "Supersatz mit nächster Übung lösen" : "Mit nächster Übung zum Supersatz",
                    systemImage: isLinkedWithNext ? "scissors" : "link"
                ) {
                    mutate { try repository.toggleSuperset(entry) }
                }
            }
            Section {
                if index > 0 {
                    Button("Nach oben", systemImage: "arrow.up") { mutate { try repository.move(entry, to: index - 1) } }
                }
                if index + 1 < count {
                    Button("Nach unten", systemImage: "arrow.down") { mutate { try repository.move(entry, to: index + 1) } }
                }
            }
            Button("Übung entfernen", systemImage: "trash", role: .destructive) {
                mutate { try repository.remove(entry) }
            }
        } label: {
            RoundIconLabel(systemImage: "ellipsis")
        }
        .accessibilityLabel("Aktionen")
    }

    // MARK: Ziele und Notizen

    private var targetsAndNotes: some View {
        let notes = entry.exercise?.notes(for: entry.variant) ?? []
        return FlowChips {
            ChipButton(targetSummary, systemImage: "target", color: GravityColor.textSecondary) {
                onAction(.editTargets(entry))
            }
            ForEach(notes) { note in
                ChipButton(note.text, systemImage: "note.text", color: GravityColor.warning) {
                    onAction(.editNote(note))
                }
            }
            if notes.isEmpty {
                ChipButton("Notiz hinzufügen", systemImage: "doc") { onAction(.addNote(entry)) }
            }
        }
    }

    private var targetSummary: String {
        var parts: [String] = []
        if let range = entry.effectiveRepRange {
            parts.append(String(localized: "\(range.lower)–\(range.upper) Wdh."))
        }
        if let rir = entry.effectiveTargetRIR {
            parts.append(String(localized: "RIR \(rir)"))
        }
        if let rest = entry.effectiveRestSeconds {
            parts.append(String(localized: "Pause \(GravityFormat.clock(TimeInterval(rest)))"))
        }
        return parts.isEmpty ? String(localized: "Ziele festlegen") : parts.joined(separator: " · ")
    }

    // MARK: Sätze

    private var setTable: some View {
        let kind = entry.exercise?.kind ?? .weightReps
        let columns = PlanSetColumns(kind: kind)
        let sets = entry.orderedSets
        return VStack(spacing: SetTableLayout.spacing) {
            SetTableHeader(columns: columns.titles)
            ForEach(Array(sets.enumerated()), id: \.element.id) { offset, set in
                PlannedSetRow(
                    set: set,
                    number: sets[...offset].count { $0.type != .warmup },
                    columns: columns,
                    repRange: entry.effectiveRepRange,
                    weightStep: entry.exercise?.weightStep(for: entry.variant) ?? 2.5,
                    canDelete: sets.count > 1,
                    repository: repository,
                    mutate: mutate
                )
            }
        }
        .id(revision)
    }

    // MARK: Bindings

    private static let restOptions = [30, 45, 60, 90, 120, 150, 180, 240, 300]

    private var restBinding: Binding<Int?> {
        Binding {
            entry.restSeconds
        } set: { seconds in
            mutate {
                entry.restSeconds = seconds
                try repository.save()
            }
        }
    }

    private func variantBinding(_ variants: [ExerciseVariant]) -> Binding<UUID?> {
        Binding {
            entry.variant?.id
        } set: { id in
            mutate {
                entry.variant = variants.first { $0.id == id }
                try repository.save()
            }
        }
    }
}

extension ExerciseThumbnail {
    /// Vorschaubild einer Plan-Übung: Muskelkarte mit Haupt- und Nebenmuskeln.
    init(entry: PlanExercise, size: CGFloat = 48) {
        self.init(
            primary: entry.exercise?.muscles(.primary) ?? [],
            secondary: entry.exercise?.muscles(.secondary) ?? [],
            kind: entry.exercise?.kind ?? .weightReps,
            size: size
        )
    }
}

/// Spalten der Satz-Tabelle je Übungsart. Bei Bodyweight-Übungen ist das Gewicht Zusatz bzw. Unterstützung.
struct PlanSetColumns {
    let showsWeight: Bool
    let showsReps: Bool
    let weightTitle: String

    init(kind: ExerciseKind) {
        switch kind {
        case .weightReps:
            self.init(showsWeight: true, showsReps: true, weightTitle: String(localized: "Gewicht"))
        case .weightedBodyweight:
            self.init(showsWeight: true, showsReps: true, weightTitle: String(localized: "Zusatz"))
        case .assistedBodyweight:
            self.init(showsWeight: true, showsReps: true, weightTitle: String(localized: "Hilfe"))
        case .bodyweight:
            self.init(showsWeight: false, showsReps: true, weightTitle: "")
        case .duration, .cardio:
            self.init(showsWeight: false, showsReps: false, weightTitle: "")
        }
    }

    private init(showsWeight: Bool, showsReps: Bool, weightTitle: String) {
        self.showsWeight = showsWeight
        self.showsReps = showsReps
        self.weightTitle = weightTitle
    }

    var titles: [String] {
        var titles: [String] = []
        if showsWeight { titles.append(weightTitle) }
        if showsReps { titles.append(String(localized: "Wdh.")) }
        if titles.isEmpty { titles.append(String(localized: "Werte im Training")) }
        return titles
    }
}

/// Eine Zeile der Satz-Tabelle: Satznummer mit Typ-Menü, Zielgewicht und Ziel-Wiederholungen.
struct PlannedSetRow: View {
    let set: PlannedSet
    let number: Int
    let columns: PlanSetColumns
    let repRange: RepRange?
    let weightStep: Double
    let canDelete: Bool
    let repository: any PlanRepository
    let mutate: @MainActor (_ action: () throws -> Void) -> Void

    @State private var weightText: String
    @State private var repsText: String

    init(
        set: PlannedSet,
        number: Int,
        columns: PlanSetColumns,
        repRange: RepRange?,
        weightStep: Double,
        canDelete: Bool,
        repository: any PlanRepository,
        mutate: @escaping @MainActor (_ action: () throws -> Void) -> Void
    ) {
        self.set = set
        self.number = number
        self.columns = columns
        self.repRange = repRange
        self.weightStep = weightStep
        self.canDelete = canDelete
        self.repository = repository
        self.mutate = mutate
        _weightText = State(initialValue: set.targetWeight.map { MetricKind.weight(step: weightStep).format($0) } ?? "")
        _repsText = State(initialValue: set.targetReps.map(String.init) ?? "")
    }

    var body: some View {
        HStack(spacing: SetTableLayout.spacing) {
            typeMenu
            if columns.showsWeight {
                SetValueField("–", text: $weightText, unit: GravityUnits.weight.symbol)
                    .onChange(of: weightText) { _, text in saveWeight(text) }
                    .accessibilityLabel("Zielgewicht")
            }
            if columns.showsReps {
                SetValueField(repPlaceholder, text: $repsText, unit: String(localized: "Wdh."), keyboard: .numberPad)
                    .onChange(of: repsText) { _, text in saveReps(text) }
                    .accessibilityLabel("Ziel-Wiederholungen")
            }
            if !columns.showsWeight, !columns.showsReps {
                Text(set.type.displayName)
                    .font(.gravity(.subheadline))
                    .foregroundStyle(GravityColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: SetTableLayout.rowHeight)
            }
        }
    }

    private var typeMenu: some View {
        Menu {
            Picker("Satztyp", selection: typeBinding) {
                ForEach(SetType.allCases, id: \.self) { type in
                    Text(type.displayName).tag(type)
                }
            }
            if canDelete {
                Button("Satz entfernen", systemImage: "trash", role: .destructive) {
                    mutate { try repository.remove(set) }
                }
            }
        } label: {
            SetNumberBadge(badgeLabel, color: badgeColor)
        }
        .accessibilityLabel("Satz \(number), \(set.type.displayName)")
    }

    private var badgeLabel: String {
        switch set.type {
        case .working: "\(number)"
        case .warmup: "W"
        case .drop: "D"
        case .failure: "F"
        case .maxTest: "T"
        }
    }

    private var badgeColor: Color {
        switch set.type {
        case .working: GravityColor.textPrimary
        case .warmup: GravityColor.warning
        case .drop: GravityColor.occupancy
        case .failure: GravityColor.negative
        case .maxTest: GravityColor.highlight
        }
    }

    private var repPlaceholder: String {
        repRange.map { "\($0.lower)–\($0.upper)" } ?? "–"
    }

    private var typeBinding: Binding<SetType> {
        Binding {
            set.type
        } set: { type in
            mutate {
                set.type = type
                try repository.save()
            }
        }
    }

    private func saveWeight(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard trimmed.isEmpty || MetricKind.weight(step: weightStep).parse(trimmed) != nil else { return }
        set.targetWeight = trimmed.isEmpty ? nil : MetricKind.weight(step: weightStep).parse(trimmed)
        try? repository.save()
    }

    private func saveReps(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard trimmed.isEmpty || Int(trimmed) != nil else { return }
        set.targetReps = Int(trimmed).map { max($0, 0) }
        try? repository.save()
    }
}

/// Bricht Chips bei Bedarf in mehrere Zeilen um.
struct FlowChips<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        FlowLayout(spacing: GravitySpacing.xSmall) {
            content
        }
    }
}
