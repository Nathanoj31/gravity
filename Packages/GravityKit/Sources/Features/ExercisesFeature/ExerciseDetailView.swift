import Analytics
import DesignSystem
import Domain
import InsightsEngine
import Persistence
import SwiftData
import SwiftUI

/// Übungs-Detailseite (EX-09): Angaben, Verlauf mit geschätztem 1RM, Bestleistungen, letzte Einheiten,
/// Geräte-Varianten, Notizen und Ersatzübungen.
public struct ExerciseDetailView: View {
    private let exercise: Exercise
    private let repository: any ExerciseRepository

    @State private var sheet: DetailSheet?
    @State private var errorMessage: String?
    @State private var range = TimeRangeSelection(range: .quarter)
    @State private var metric = "oneRepMax"
    @Query(GravityQueries.bodyMeasurements) private var measurements: [BodyMeasurement]

    public init(exercise: Exercise, repository: any ExerciseRepository) {
        self.exercise = exercise
        self.repository = repository
    }

    public var body: some View {
        SkeletonGate(.detail, title: exercise.name) {
            page
        }
    }

    @ViewBuilder private var page: some View {
        let history = ExerciseHistory(exercise: exercise)
        DetailScreen(exercise.name) {
            ExerciseProgressHero(exercise: exercise, history: history, range: $range, metric: $metric)
        } content: {
            infoPanel
            if let cues = ExerciseGuide.cues(for: exercise.name) {
                ExerciseGuidePanel(cues: cues)
            }
            SkillStagePanel(exercise: exercise)
            ExerciseGoalsPanel(exercise: exercise, repository: repository)
            let strength = history.relativeStrength(
                exerciseName: exercise.name,
                bodyWeights: measurements.filter { $0.kind == .bodyWeight }.map { DatedValue(date: $0.date, value: $0.value) }
            )
            StrengthLevelPanel(report: strength)
            // Relativ nur bei Grundübungen und Körpergewichtsübungen; bei Curls o. Ä. sagt die Zahl wenig.
            if strength.lift != nil || [.bodyweight, .weightedBodyweight, .assistedBodyweight].contains(exercise.kind) {
                RelativeStrengthPanel(report: strength)
            }
            ExerciseHistoryPanels(history: history)
            if exercise.isUnilateral {
                SideBalancePanel(history: history)
            }
            VariantsSection(exercise: exercise, repository: repository) { sheet = $0 }
            NotesSection(exercise: exercise, repository: repository) { sheet = $0 }
            AlternativesSection(exercise: exercise, repository: repository, errorMessage: $errorMessage) { sheet = .alternative }
        }
        .toolbar { toolbar }
        .sheet(item: $sheet) { sheet in
            sheetContent(sheet)
        }
        .errorAlert($errorMessage)
    }

    /// Angaben als Muskelfigur mit Kurzinfos daneben (Variante 17A, 09.12.2026).
    private var infoPanel: some View {
        let primary = exercise.muscles(.primary)
        let secondary = exercise.muscles(.secondary).subtracting(primary)
        let facts = [
            exercise.kind.displayName,
            exercise.equipment.displayName,
            exercise.isUnilateral ? String(localized: "Einseitig") : nil,
        ].compactMap(\.self).joined(separator: " · ")
        return HStack(spacing: GravitySpacing.medium) {
            ExerciseThumbnail(primary: primary, secondary: secondary, kind: exercise.kind, size: 96)
            VStack(alignment: .leading, spacing: 6) {
                if !primary.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xxSmall) {
                        Text(MuscleSelectionView.summary(primary))
                            .font(.gravity(.subheadline, weight: .semibold))
                            .foregroundStyle(GravityColor.Data.strength)
                        if !secondary.isEmpty {
                            Text("· \(MuscleSelectionView.summary(secondary))")
                                .font(.gravity(.subheadline))
                                .foregroundStyle(GravityColor.textSecondary)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                Text(facts)
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.textSecondary)
                if let rest = exercise.defaultRestSeconds {
                    Text("Pause \(GravityFormat.clock(TimeInterval(rest)))")
                        .font(.gravity(.footnote))
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(GravitySpacing.medium)
        .panelSurface()
        .accessibilityElement(children: .combine)
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button {
                perform { try repository.setFavorite(!exercise.isFavorite, for: exercise) }
            } label: {
                Image(systemName: exercise.isFavorite ? "star.fill" : "star")
            }
            .accessibilityLabel(exercise.isFavorite ? "Favorit entfernen" : "Als Favorit markieren")
        }
        MoreMenuToolbarItem {
            Button("Bearbeiten", systemImage: "pencil") { sheet = .edit }
            Button(exercise.isArchived ? "Wiederherstellen" : "Archivieren", systemImage: "archivebox") {
                perform { try repository.setArchived(!exercise.isArchived, for: exercise) }
            }
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: DetailSheet) -> some View {
        switch sheet {
        case .edit:
            ExerciseEditorView(repository: repository, exercise: exercise) { _ in }
        case .variant(let variant):
            VariantEditorView(exercise: exercise, variant: variant, repository: repository)
        case .note(let note):
            NoteEditorView(exercise: exercise, note: note, repository: repository)
        case .alternative:
            ExercisePickerView(repository: repository) { alternative in
                perform { try repository.addAlternative(alternative, to: exercise) }
            }
        }
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Sheets der Detailseite.
enum DetailSheet: Identifiable {
    case edit
    case variant(ExerciseVariant?)
    case note(ExerciseNote?)
    case alternative

    var id: String {
        switch self {
        case .edit: "edit"
        case .variant(let variant): "variant-\(variant?.id.uuidString ?? "new")"
        case .note(let note): "note-\(note?.id.uuidString ?? "new")"
        case .alternative: "alternative"
        }
    }
}

/// Geräte-Varianten einer Übung (EX-05, EX-07).
struct VariantsSection: View {
    let exercise: Exercise
    let repository: any ExerciseRepository
    let onSheet: @MainActor (DetailSheet) -> Void

    var body: some View {
        GravityPanel(
            "Geräte",
            footer: String(localized: "Z. B. zwei Butterfly-Maschinen verschiedener Marken. „Letztes Mal“-Werte gelten pro Gerät.")
        ) {
            ForEach(exercise.activeVariants) { variant in
                Button {
                    onSheet(.variant(variant))
                } label: {
                    PanelItem(variant.name, subtitle: variant.summary, systemImage: "gearshape.fill", tint: GravityColor.body) {
                        PanelChevron()
                    }
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Archivieren", systemImage: "archivebox") {
                        try? repository.setArchived(true, for: variant)
                    }
                }
            }
            PanelAddRow(title: String(localized: "Gerät hinzufügen")) { onSheet(.variant(nil)) }
        }
    }
}

/// Trainingsnotizen, z. B. Sitzeinstellung (EX-08).
struct NotesSection: View {
    let exercise: Exercise
    let repository: any ExerciseRepository
    let onSheet: @MainActor (DetailSheet) -> Void

    var body: some View {
        GravityPanel("Notizen") {
            ForEach((exercise.notes ?? []).sorted { $0.updatedAt > $1.updatedAt }) { note in
                Button {
                    onSheet(.note(note))
                } label: {
                    PanelItem(
                        note.text,
                        subtitle: note.variant?.name ?? String(localized: "Alle Geräte"),
                        systemImage: "note.text",
                        tint: GravityColor.warning
                    ) {
                        PanelChevron()
                    }
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Löschen", systemImage: "trash", role: .destructive) {
                        try? repository.delete(note)
                    }
                }
            }
            PanelAddRow(title: String(localized: "Notiz hinzufügen")) { onSheet(.note(nil)) }
        }
    }
}

extension ExerciseVariant {
    /// Kurzbeschreibung wie „Maschine · Schritt 5 kg“.
    var summary: String {
        var parts = [equipment.displayName, String(localized: "Schritt \(GravityFormat.weight(weightStep))")]
        if let barWeight {
            parts.append(String(localized: "Stange \(GravityFormat.weight(barWeight))"))
        }
        if isPlateLoaded {
            parts.append(String(localized: "Scheiben"))
        }
        return parts.joined(separator: " · ")
    }
}

/// Hinterlegte Ersatzübungen (EX-10). Im Training stehen sie beim Tausch ganz oben (WO-14).
struct AlternativesSection: View {
    let exercise: Exercise
    let repository: any ExerciseRepository
    @Binding var errorMessage: String?
    let onAdd: @MainActor () -> Void

    var body: some View {
        GravityPanel(
            "Ersatzübungen",
            footer: String(localized: """
            Ist ein Gerät belegt, tauschst du im Training per Tipp. Übungen mit denselben primären Muskeln \
            schlägt Gravity zusätzlich vor. Gedrückt halten zum Entfernen.
            """)
        ) {
            ForEach(exercise.orderedAlternatives) { alternative in
                HStack(spacing: GravitySpacing.small) {
                    ExerciseThumbnail(
                        primary: alternative.muscles(.primary),
                        secondary: alternative.muscles(.secondary),
                        kind: alternative.kind,
                        size: 30
                    )
                    Text(alternative.name)
                        .foregroundStyle(GravityColor.textPrimary)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: PanelMetrics.rowMinHeight)
                .contentShape(.rect)
                .contextMenu {
                    Button("Entfernen", systemImage: "trash", role: .destructive) {
                        do {
                            try repository.removeAlternative(alternative, from: exercise)
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    }
                }
            }
            PanelAddRow(title: String(localized: "Ersatzübung hinzufügen"), action: onAdd)
        }
    }
}
