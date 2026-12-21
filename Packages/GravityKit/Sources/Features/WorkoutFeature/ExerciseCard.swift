import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

/// Karte einer Übung im Training: Kopf mit Vorschaubild und Aktionen, Gerät und Notizen,
/// Tagesziel, Sätze und „Satz hinzufügen“ (WO-03 bis WO-10, EX-05, EX-08).
///
/// Bewusst schlank, weil sie im Gym unter Belastung bedient wird: Seltenes („Letztes Mal“, Notiz,
/// Platten) steckt im „…“-Menü, die aktuelle Übung erkennt man an ihrer dunkleren Fläche statt an einem Label oder Rahmen.
struct ExerciseCard: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise
    let isCurrent: Bool
    /// Gemeinsamer Zustand beim Ziehen von Übungen (Supersatz, Verschieben).
    let dragTracker: ExerciseDragTracker
    let onAction: @MainActor (ExerciseCardAction) -> Void
    /// Eine andere Übung schwebt per Drag über der Karte: Loslassen verbindet beide zum Supersatz.
    @State private var isSupersetTarget = false
    @AppStorage(PinnedNotes.storageKey) private var pinnedStorage = ""

    /// Fläche der aktuellen Übung: eine Stufe dunkler als der Seitenhintergrund.
    static let currentFill = Color(hex: 0x0D0E12)

    private var isLiveCurrent: Bool {
        isCurrent && editor.mode == .live
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: GravitySpacing.small) {
                header
                CalisthenicsInfoLine(editor: editor, entry: entry)
                notes
                if editor.mode == .live {
                    CoachingHints(editor: editor, entry: entry)
                }
                if entry.exercise?.kind.usesBodyweight == true && editor.currentBodyweight == nil {
                    BodyweightPrompt(editor: editor)
                }
                sets
            }
            .padding(GravitySpacing.medium)
            footer
        }
        // Die aktuelle Übung liegt tiefer als die übrigen Karten (dunklere Fläche), statt rot umrandet zu
        // sein. Die Eingabefelder heben sich darauf stärker ab.
        .panelSurface(fill: isLiveCurrent ? Self.currentFill : GravityColor.surface)
        .overlay {
            if isSupersetTarget {
                SupersetDropOverlay()
            }
        }
        .exerciseDropTarget(editor: editor, tracker: dragTracker, excluding: entry.id, isTargeted: $isSupersetTarget) { dragged in
            editor.joinSuperset(dragged, with: entry)
        }
        .animation(.snappy, value: isLiveCurrent)
        .animation(.snappy, value: isSupersetTarget)
    }

    /// Name und darunter eine graue Textzeile (Variante 1A): Muskel, Gerät, Einstellungen.
    /// Kein Vorschaubild und keine Kapseln, damit die Karte im Gym ruhig bleibt.
    private var header: some View {
        HStack(alignment: .top, spacing: GravitySpacing.small) {
            // Der Name ist der Griff: lange halten und auf eine andere Übung ziehen.
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.exercise?.name ?? String(localized: "Gelöschte Übung"))
                    .font(.gravity(.title3, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                    .exerciseDragHandle(for: entry, tracker: dragTracker)
                    .accessibilityHint("Lange halten und ziehen: auf eine Übung für einen Supersatz, zwischen zwei Übungen zum Verschieben")
                infoLine
            }
            ExerciseActionsMenu(editor: editor, entry: entry, onAction: onAction)
        }
    }

    /// „Brust · Langhantel · Bank 4“. Gerät und Einstellungen sind antippbar (Auswahl bzw. Sheet).
    private var infoLine: some View {
        let muscle = entry.exercise?.muscles(.primary).min { $0.rawValue < $1.rawValue }
        let settings = editor.machineSettings(for: entry)
        let hasVariants = !(entry.exercise?.activeVariants.isEmpty ?? true)
        return InfoLine {
            if let muscle {
                Text(muscle.displayName)
            }
            if hasVariants {
                VariantMenu(editor: editor, entry: entry)
            }
            if !settings.isEmpty {
                Button {
                    onAction(.machineSettings(entry))
                } label: {
                    InfoLineItem(settings.summary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Geräte-Einstellungen: \(settings.summary)"))
            }
        }
    }

    /// Angeheftete Notizen („Griff enger“) zuerst und mit Haken zum Erledigen, danach die festen Notizen.
    @ViewBuilder private var notes: some View {
        let pinned = PinnedNotes(storage: pinnedStorage)
        let notes = entry.exercise?.notes(for: entry.variant) ?? []
        ForEach(notes.filter { pinned.contains($0.id) }) { note in
            PinnedNoteRow(text: note.text) {
                onAction(.resolveNote(note))
            }
        }
        ForEach(notes.filter { !pinned.contains($0.id) }) { note in
            Button {
                onAction(.editNote(entry))
            } label: {
                Label(note.text, systemImage: "note.text")
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.warning)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(GravitySpacing.small)
                    .background(GravityColor.warning.opacity(0.1), in: .rect(cornerRadius: GravityRadius.icon, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    private var sets: some View {
        let groups = entry.setGroups
        let nextOrder = groups.first { !$0.isCompleted }?.order
        let lastCompletedOrder = groups.last { $0.isCompleted }?.order
        let firstWarmup = groups.first { $0.type == .warmup }?.id
        let lastWarmupIndex = groups.lastIndex { $0.type == .warmup }
        return VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                // Aufwärmsätze unter einer kleinen Überschrift, durch eine Linie von den Arbeitssätzen getrennt (9A).
                if group.id == firstWarmup {
                    Text("Aufwärmen")
                        .font(.gravity(.caption, weight: .semibold))
                        .foregroundStyle(GravityColor.textTertiary)
                        .padding(.leading, 44)
                }
                if let lastWarmupIndex, index == lastWarmupIndex + 1 {
                    Rectangle()
                        .fill(GravityColor.hairline)
                        .frame(height: 1)
                        .padding(.vertical, GravitySpacing.xxSmall)
                }
                SetGroupRow(
                    editor: editor,
                    entry: entry,
                    group: group,
                    number: groups[...index].count { $0.type != .warmup },
                    isNext: group.order == nextOrder,
                    // Der zuletzt abgehakte Satz zeigt die große RIR-Auswahl, solange er ohne RIR ist oder
                    // seine Übung noch läuft (dann sieht man in der Pause die gewählte Zahl).
                    asksForRIR: group.order == lastCompletedOrder && (group.sets.first?.rir == nil || isLiveCurrent),
                    isActive: isLiveCurrent && group.order == nextOrder
                )
                .id(SetRowID.make(entry: entry.id, order: group.order))
            }
        }
        .padding(.top, GravitySpacing.xxSmall)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(GravityColor.hairline)
                .frame(height: 1)
            Button {
                editor.addSet(to: entry)
            } label: {
                Label("Satz hinzufügen", systemImage: "plus")
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }
}

/// Angeheftete Notiz oben in der Übungskarte (EX-13, Variante 7B): ohne Fläche, nur Nadel, Text und
/// „Erledigt“. „Erledigt“ löscht die Notiz.
struct PinnedNoteRow: View {
    let text: String
    let onResolve: @MainActor () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xSmall) {
            Image(systemName: "pin.fill")
                .font(.gravity(.caption, weight: .bold))
                .foregroundStyle(GravityColor.warning)
                .accessibilityHidden(true)
            Text(text)
                .font(.gravity(.subheadline, weight: .medium))
                .foregroundStyle(GravityColor.textSecondary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Erledigt", action: onResolve)
                .font(.gravity(.footnote, weight: .semibold))
                .foregroundStyle(GravityColor.textTertiary)
                .buttonStyle(.plain)
                .padding(.vertical, GravitySpacing.xSmall)
                .contentShape(.rect)
                .accessibilityLabel("Notiz erledigt")
        }
    }
}

/// Graue Textzeile unter dem Übungsnamen, Teile mit „·“ getrennt (Varianten 1A und 11A).
/// Passt sie nicht in eine Zeile, stehen die Teile untereinander statt abgeschnitten.
struct InfoLine<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(vertical: false)
            row(vertical: true)
        }
        .font(.gravity(.subheadline, weight: .medium))
        .foregroundStyle(GravityColor.textTertiary)
    }

    @ViewBuilder private func row(vertical: Bool) -> some View {
        Group(subviews: content) { subviews in
            if vertical {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(subviews) { $0.lineLimit(1) }
                }
            } else {
                HStack(spacing: 5) {
                    ForEach(subviews) { subview in
                        if subview.id != subviews.first?.id {
                            Text(verbatim: "·").accessibilityHidden(true)
                        }
                        subview.lineLimit(1).fixedSize()
                    }
                }
            }
        }
    }
}

/// Antippbarer Teil einer `InfoLine`: etwas heller als der übrige Text, damit man ihn als Knopf erkennt.
struct InfoLineItem<Leading: View>: View {
    let title: String
    let leading: Leading

    init(_ title: String, @ViewBuilder leading: () -> Leading) {
        self.title = title
        self.leading = leading()
    }

    var body: some View {
        HStack(spacing: 4) {
            leading
            Text(title)
        }
        .foregroundStyle(GravityColor.textSecondary)
        .contentShape(.rect)
    }
}

extension InfoLineItem where Leading == EmptyView {
    init(_ title: String) {
        self.init(title) { EmptyView() }
    }
}

extension ExerciseThumbnail {
    /// Vorschaubild passend zur Übung im Training: Muskelkarte mit Haupt- und Nebenmuskeln.
    init(entry: WorkoutExercise, size: CGFloat = 48) {
        self.init(
            primary: entry.exercise?.muscles(.primary) ?? [],
            secondary: entry.exercise?.muscles(.secondary) ?? [],
            kind: entry.exercise?.kind ?? .weightReps,
            size: size
        )
    }
}

/// Auswahl des Geräts (EX-05). Erscheint nur, wenn die Übung Geräte-Varianten hat.
struct VariantMenu: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise

    var body: some View {
        let variants = entry.exercise?.activeVariants ?? []
        if !variants.isEmpty {
            Menu {
                Button("Ohne Gerät") { editor.changeVariant(of: entry, to: nil) }
                ForEach(variants) { variant in
                    Button(variant.name) { editor.changeVariant(of: entry, to: variant) }
                }
            } label: {
                InfoLineItem(entry.variant?.name ?? String(localized: "Gerät wählen"))
            }
        }
    }
}

/// Aktionen einer Karte, die ein Sheet in der Liste öffnen.
enum ExerciseCardAction {
    case editNote(WorkoutExercise)
    /// Angeheftete Notiz abhaken: Sie hat ihren Zweck erfüllt und wird gelöscht.
    case resolveNote(ExerciseNote)
    /// „Gerät belegt“ bzw. „Übung tauschen“: später, andere Übung vorziehen oder Ersatzübung.
    case swap(WorkoutExercise)
    case plates(WorkoutExercise)
    case lastTime(WorkoutExercise)
    case machineSettings(WorkoutExercise)
}

/// Aktionen einer Übung: Supersatz, Reihenfolge, „Gerät belegt“, Ersatz, Aufwärmen, Platten, Einstellungen, Notiz, Entfernen
/// (WO-05, WO-07, WO-13 bis WO-15, EX-08).
struct ExerciseActionsMenu: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise
    let onAction: @MainActor (ExerciseCardAction) -> Void
    @State private var isConfirmingRemoval = false

    var body: some View {
        let exercises = editor.exercises
        let index = exercises.firstIndex { $0.id == entry.id } ?? 0
        let isUntouched = !entry.setGroups.contains(where: \.isCompleted)
        let current = editor.mode == .live ? editor.currentExercise : nil
        Menu {
            Section {
                // Gerät gerade frei: diese Übung vor die aktuelle ziehen.
                if let current, current.id != entry.id, entry.setGroups.contains(where: { !$0.isCompleted }),
                   let currentIndex = exercises.firstIndex(where: { $0.id == current.id }), currentIndex < index {
                    Button("Jetzt machen", systemImage: "arrow.up.to.line") { editor.move(entry, before: current) }
                }
                if isUntouched {
                    Button(
                        editor.mode == .live ? "Gerät belegt / tauschen…" : "Übung tauschen…",
                        systemImage: "arrow.triangle.swap"
                    ) { onAction(.swap(entry)) }
                }
                if !editor.warmupSets(for: entry).isEmpty, !entry.setGroups.contains(where: { $0.type == .warmup }) {
                    Button("Aufwärmsätze hinzufügen", systemImage: "flame") { _ = editor.addWarmups(to: entry) }
                }
                if editor.plateCalculator(for: entry) != nil {
                    Button("Platten…", systemImage: "circle.grid.2x1") { onAction(.plates(entry)) }
                }
            }
            if index + 1 < exercises.count {
                Button(
                    editor.continuesSuperset(entry) ? "Supersatz lösen" : "Supersatz mit nächster Übung",
                    systemImage: "link"
                ) { editor.toggleSuperset(entry) }
            }
            if index > 0 {
                Button("Nach oben", systemImage: "arrow.up") { editor.move(entry, by: -1) }
            }
            if index + 1 < exercises.count {
                Button("Nach unten", systemImage: "arrow.down") { editor.move(entry, by: 1) }
            }
            Section {
                if !editor.lastPerformance(for: entry).groups.isEmpty {
                    Button("Letztes Mal ansehen", systemImage: "clock.arrow.circlepath") { onAction(.lastTime(entry)) }
                }
                Button("Geräte-Einstellungen", systemImage: "slider.horizontal.3") { onAction(.machineSettings(entry)) }
                Button("Notiz", systemImage: "note.text") { onAction(.editNote(entry)) }
            }
            Button("Übung entfernen", systemImage: "trash", role: .destructive) { isConfirmingRemoval = true }
        } label: {
            CircleIconLabel(systemImage: "ellipsis", size: 36)
        }
        .accessibilityLabel("Aktionen")
        .confirmationDialog("Übung mit allen Sätzen entfernen?", isPresented: $isConfirmingRemoval, titleVisibility: .visible) {
            Button("Entfernen", role: .destructive) { editor.remove(entry) }
        }
    }
}

/// Hinweis, wenn für Bodyweight-Übungen noch kein Körpergewicht bekannt ist (WO-09).
struct BodyweightPrompt: View {
    let editor: WorkoutEditor
    @State private var isEntering = false
    @State private var text = ""

    var body: some View {
        Button {
            isEntering = true
        } label: {
            Label("Körpergewicht eintragen, damit es ins Volumen zählt", systemImage: "scalemass")
                .font(.gravity(.footnote, weight: .medium))
        }
        .alert("Körpergewicht", isPresented: $isEntering) {
            TextField(GravityUnits.weight.symbol, text: $text)
                .keyboardType(.decimalPad)
            Button("Abbrechen", role: .cancel) {}
            Button("Sichern") {
                if let kilograms = MetricKind.weight(step: 0.1).parse(text), kilograms > 0 {
                    editor.logBodyweight(kilograms)
                }
            }
        } message: {
            Text("Wird gespeichert und bei Bodyweight-Sätzen eingerechnet.")
        }
    }
}

/// Scroll-Ziel einer Satzzeile, damit die Liste nach dem Haken zum nächsten Satz rückt.
enum SetRowID {
    static func make(entry: UUID, order: Int) -> String {
        "set-\(entry.uuidString)-\(order)"
    }
}
