import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Übungs-Detailseite (EX-09): Angaben, Verlauf mit geschätztem 1RM, Bestleistungen, letzte Einheiten,
/// Geräte-Varianten, Notizen und Ersatzübungen.
public struct ExerciseDetailView: View {
    private let exercise: Exercise
    private let repository: any ExerciseRepository

    @State private var sheet: DetailSheet?
    @State private var errorMessage: String?

    public init(exercise: Exercise, repository: any ExerciseRepository) {
        self.exercise = exercise
        self.repository = repository
    }

    public var body: some View {
        List {
            infoSection
            ExerciseProgressSection(exercise: exercise)
            VariantsSection(exercise: exercise, repository: repository) { sheet = $0 }
            NotesSection(exercise: exercise, repository: repository) { sheet = $0 }
            AlternativesSection(exercise: exercise, repository: repository, errorMessage: $errorMessage) { sheet = .alternative }
        }
        .scrollContentBackground(.hidden)
        .background(GravityColor.background)
        .navigationTitle(exercise.name)
        .toolbar { toolbar }
        .sheet(item: $sheet) { sheet in
            sheetContent(sheet)
        }
        .errorAlert($errorMessage)
    }

    private var infoSection: some View {
        Section {
            LabeledContent("Typ", value: exercise.kind.displayName)
            LabeledContent("Equipment", value: exercise.equipment.displayName)
            if exercise.isUnilateral {
                LabeledContent("Ausführung", value: String(localized: "Einseitig (links/rechts)"))
            }
            LabeledContent("Primär", value: MuscleSelectionView.summary(exercise.muscles(.primary)))
            LabeledContent("Sekundär", value: MuscleSelectionView.summary(exercise.muscles(.secondary)))
            if let rest = exercise.defaultRestSeconds {
                LabeledContent("Pause", value: GravityFormat.clock(TimeInterval(rest)))
            }
        }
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
        ToolbarItem(placement: .secondaryAction) {
            Menu("Mehr", systemImage: "ellipsis") {
                Button("Bearbeiten", systemImage: "pencil") { sheet = .edit }
                Button(exercise.isArchived ? "Wiederherstellen" : "Archivieren", systemImage: "archivebox") {
                    perform { try repository.setArchived(!exercise.isArchived, for: exercise) }
                }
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
        Section {
            ForEach(exercise.activeVariants) { variant in
                Button {
                    onSheet(.variant(variant))
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(variant.name)
                            .foregroundStyle(GravityColor.textPrimary)
                        Text(variant.summary)
                            .font(.footnote)
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                }
                .swipeActions {
                    Button("Archivieren", systemImage: "archivebox") {
                        try? repository.setArchived(true, for: variant)
                    }
                }
            }
            Button("Gerät hinzufügen", systemImage: "plus") { onSheet(.variant(nil)) }
        } header: {
            Text("Geräte")
        } footer: {
            Text("Z. B. zwei Butterfly-Maschinen verschiedener Marken. „Letztes Mal“-Werte gelten pro Gerät.")
        }
    }
}

/// Trainingsnotizen, z. B. Sitzeinstellung (EX-08).
struct NotesSection: View {
    let exercise: Exercise
    let repository: any ExerciseRepository
    let onSheet: @MainActor (DetailSheet) -> Void

    var body: some View {
        Section("Notizen") {
            ForEach((exercise.notes ?? []).sorted { $0.updatedAt > $1.updatedAt }) { note in
                Button {
                    onSheet(.note(note))
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(note.text)
                            .foregroundStyle(GravityColor.textPrimary)
                        Text(note.variant?.name ?? String(localized: "Alle Geräte"))
                            .font(.footnote)
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                }
                .swipeActions {
                    Button("Löschen", systemImage: "trash", role: .destructive) {
                        try? repository.delete(note)
                    }
                }
            }
            Button("Notiz hinzufügen", systemImage: "plus") { onSheet(.note(nil)) }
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
        Section {
            ForEach(exercise.orderedAlternatives) { alternative in
                Text(alternative.name)
                    .swipeActions {
                        Button("Entfernen", systemImage: "trash", role: .destructive) {
                            do {
                                try repository.removeAlternative(alternative, from: exercise)
                            } catch {
                                errorMessage = error.localizedDescription
                            }
                        }
                    }
            }
            Button("Ersatzübung hinzufügen", systemImage: "plus", action: onAdd)
        } header: {
            Text("Ersatzübungen")
        } footer: {
            Text("Ist ein Gerät belegt, tauschst du im Training per Tipp. Übungen mit denselben primären Muskeln schlägt Gravity zusätzlich vor.")
        }
    }
}
