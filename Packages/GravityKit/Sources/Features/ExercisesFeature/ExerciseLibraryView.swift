import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Übungsbibliothek zum Auswählen (EX-04): Suche, Filter nach Muskelgruppe und Gerät,
/// eigene Übung anlegen, Infos zur Übung und wahlweise Mehrfachauswahl.
public struct ExerciseLibraryView: View {
    public enum SelectionMode: Sendable {
        /// Antippen wählt die Übung und schließt die Bibliothek.
        case single
        /// Übungen sammeln und mit „Hinzufügen“ übernehmen, z. B. im Plan-Builder.
        case multiple
    }

    private let repository: any ExerciseRepository
    private let mode: SelectionMode
    private let onPick: @MainActor ([Exercise]) -> Void

    @Environment(\.dismiss) private var dismiss
    @Query(GravityQueries.activeExercises) private var exercises: [Exercise]
    @State private var query = ""
    @State private var muscle: MuscleGroup?
    @State private var equipment: Equipment?
    /// Gewählte Übungen in der Reihenfolge des Antippens.
    @State private var selection: [UUID] = []
    @State private var isCreating = false
    @State private var detail: Exercise?

    public init(
        repository: any ExerciseRepository,
        mode: SelectionMode,
        onPick: @escaping @MainActor ([Exercise]) -> Void
    ) {
        self.repository = repository
        self.mode = mode
        self.onPick = onPick
    }

    public var body: some View {
        NavigationStack {
            // Gleicher Look wie Übungen und Skills: Sternenhimmel, Abschnitte als Panels mit Symbol-Titeln.
            GravityList(backdrop: .overview) {
                filterBar
                content
            }
            .navigationTitle("Bibliothek")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Suchen")
            .toolbar { toolbar }
            .navigationDestination(item: $detail) { exercise in
                ExerciseDetailView(exercise: exercise, repository: repository)
            }
            .sheet(isPresented: $isCreating) {
                ExerciseEditorView(repository: repository, exercise: nil, initialName: query) { created in
                    switch mode {
                    case .single: pick([created])
                    case .multiple: selection.append(created.id)
                    }
                }
            }
        }
        .gravitySheet()
    }

    // MARK: Inhalt

    @ViewBuilder private var content: some View {
        let matches = filtered
        let isFiltering = !query.isEmpty || muscle != nil || equipment != nil
        let favorites = matches.filter(\.isFavorite)
        let custom = matches.filter { !$0.isBuiltIn }

        if !isFiltering, !favorites.isEmpty {
            Section {
                ForEach(favorites) { row($0) }
            } header: {
                SectionTitle(String(localized: "Favoriten"))
            }
        }
        Section {
            createRow
            ForEach(custom) { row($0) }
        } header: {
            SectionTitle(String(localized: "Eigene Übungen"))
        }
        ForEach(LibraryLetterGroup.make(matches.filter(\.isBuiltIn))) { group in
            Section {
                ForEach(group.exercises) { row($0) }
            } header: {
                SectionTitle(group.letter)
            }
        }
        if matches.isEmpty, isFiltering {
            PanelEmptyState(
                "Keine Treffer",
                message: query.isEmpty
                    ? String(localized: "Kein Treffer für diese Filter.")
                    : String(localized: "Für „\(query)“ gibt es keine Übung."),
                systemImage: "magnifyingglass",
                isFramed: false
            )
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }

    private var filtered: [Exercise] {
        exercises.filter { exercise in
            TextSearch.matches(exercise.name, query: query)
                && (muscle.map { exercise.muscles(.primary).union(exercise.muscles(.secondary)).contains($0) } ?? true)
                && (equipment.map { exercise.equipment == $0 } ?? true)
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private var filterBar: some View {
        ScrollView(.horizontal) {
            HStack(spacing: GravitySpacing.xSmall) {
                Menu {
                    Picker("Muskelgruppe", selection: $muscle) {
                        Text("Alle Gruppen").tag(MuscleGroup?.none)
                        ForEach(MuscleGroup.allCases, id: \.self) { Text($0.displayName).tag(MuscleGroup?.some($0)) }
                    }
                } label: {
                    FilterLabel(title: muscle?.displayName ?? String(localized: "Alle Gruppen"), isActive: muscle != nil)
                }
                Menu {
                    Picker("Gerät", selection: $equipment) {
                        Text("Alle Geräte").tag(Equipment?.none)
                        ForEach(Equipment.allCases, id: \.self) { Text($0.displayName).tag(Equipment?.some($0)) }
                    }
                } label: {
                    FilterLabel(title: equipment?.displayName ?? String(localized: "Alle Geräte"), isActive: equipment != nil)
                }
            }
        }
        .scrollIndicators(.hidden)
        .listHeaderRow()
    }

    private var createRow: some View {
        Button {
            isCreating = true
        } label: {
            HStack(spacing: GravitySpacing.small) {
                Image(systemName: "plus")
                    .font(.gravity(.title3, weight: .semibold))
                    .frame(width: 48, height: 48)
                    .background(GravityColor.surfaceElevated, in: .rect(cornerRadius: 13, style: .continuous))
                Text(query.isEmpty ? String(localized: "Eigene Übung anlegen") : String(localized: "„\(query)“ anlegen"))
                    .font(.gravity(.body, weight: .medium))
                Spacer(minLength: 0)
            }
            .foregroundStyle(GravityColor.textPrimary)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func row(_ exercise: Exercise) -> some View {
        LibraryRow(
            exercise: exercise,
            mode: mode,
            isSelected: selection.contains(exercise.id),
            onInfo: { detail = exercise },
            onSelect: { select(exercise) }
        )
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        CloseToolbarItem("Abbrechen") { dismiss() }
        if mode == .multiple {
            ToolbarItem(placement: .confirmationAction) {
                Button(selection.isEmpty ? String(localized: "Hinzufügen") : String(localized: "Hinzufügen (\(selection.count))")) {
                    let byID = Dictionary(exercises.map { ($0.id, $0) }) { first, _ in first }
                    pick(selection.compactMap { byID[$0] })
                }
                .disabled(selection.isEmpty)
            }
        }
    }

    // MARK: Auswahl

    private func select(_ exercise: Exercise) {
        switch mode {
        case .single:
            pick([exercise])
        case .multiple:
            if let index = selection.firstIndex(of: exercise.id) {
                selection.remove(at: index)
            } else {
                selection.append(exercise.id)
            }
        }
    }

    private func pick(_ picked: [Exercise]) {
        guard !picked.isEmpty else { return }
        onPick(picked)
        dismiss()
    }
}

/// Übungen einer Anfangsbuchstaben-Gruppe, z. B. „B“.
struct LibraryLetterGroup: Identifiable {
    let letter: String
    let exercises: [Exercise]

    var id: String { letter }

    /// Gruppiert nach Anfangsbuchstaben; Umlaute zählen zum Grundbuchstaben, Ziffern zu „#“.
    static func make(_ exercises: [Exercise]) -> [Self] {
        var groups: [String: [Exercise]] = [:]
        var order: [String] = []
        for exercise in exercises {
            let letter = Self.letter(for: exercise.name)
            if groups[letter] == nil { order.append(letter) }
            groups[letter, default: []].append(exercise)
        }
        return order.map { Self(letter: $0, exercises: groups[$0] ?? []) }
    }

    static func letter(for name: String) -> String {
        guard let first = TextSearch.normalized(name).first, first.isLetter else { return "#" }
        return String(first).uppercased()
    }
}

/// Zeile der Bibliothek: Vorschaubild, Name, Gerät und Muskeln, Info und Auswahl-Knopf.
struct LibraryRow: View {
    let exercise: Exercise
    let mode: ExerciseLibraryView.SelectionMode
    let isSelected: Bool
    let onInfo: () -> Void
    let onSelect: () -> Void

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            Button(action: onSelect) {
                HStack(spacing: GravitySpacing.small) {
                    ExerciseThumbnail(
                        primary: exercise.muscles(.primary),
                        secondary: exercise.muscles(.secondary),
                        kind: exercise.kind
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(exercise.name)
                            .font(.gravity(.body, weight: .medium))
                            .foregroundStyle(GravityColor.textPrimary)
                        Text(subtitle)
                            .font(.gravity(.subheadline))
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            Button("Infos zu \(exercise.name)", systemImage: "info.circle", action: onInfo)
                .labelStyle(.iconOnly)
                .font(.gravity(.title3))
                .foregroundStyle(GravityColor.textTertiary)
                .buttonStyle(.plain)

            if mode == .multiple {
                Button(action: onSelect) {
                    Image(systemName: isSelected ? "checkmark" : "plus")
                        .font(.gravity(.body, weight: .bold))
                        .foregroundStyle(isSelected ? AnyShapeStyle(Color.white) : AnyShapeStyle(GravityColor.textPrimary))
                        .frame(width: 40, height: 40)
                        .background {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(isSelected ? AnyShapeStyle(TintShapeStyle.tint) : AnyShapeStyle(Color.clear))
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(isSelected ? Color.clear : GravityColor.hairline, lineWidth: 1.5)
                        }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isSelected ? "Auswahl entfernen" : "Auswählen")
                .gravityHaptic(.selection, trigger: isSelected)
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// Gerät und letzter Wert statt Muskeln (Variante 14A, 09.12.2026): die Muskeln zeigt schon das Bild.
    private var subtitle: String {
        guard let last = exercise.lastTopSetText else { return exercise.equipment.displayName }
        return String(localized: "\(exercise.equipment.displayName) · zuletzt \(last)")
    }
}

/// Kapsel eines Filters mit Symbol und Pfeil, hervorgehoben, sobald gefiltert wird.
private struct FilterLabel: View {
    let title: String
    let isActive: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "line.3.horizontal.decrease")
            Text(title)
            Image(systemName: "chevron.down")
                .font(.gravity(.caption, weight: .bold))
                .foregroundStyle(GravityColor.textTertiary)
        }
        .font(.gravity(.subheadline, weight: .semibold))
        .foregroundStyle(isActive ? AnyShapeStyle(TintShapeStyle.tint) : AnyShapeStyle(GravityColor.textPrimary))
        .padding(.horizontal, GravitySpacing.small)
        .frame(height: 38)
        .background(GravityColor.surfaceElevated, in: .capsule)
    }
}

extension Exercise {
    /// Bester Arbeitssatz im letzten abgeschlossenen Training, z. B. „80 kg × 6“ oder „10 Wdh.“; `nil` ohne Verlauf.
    /// Bester = höchste Last, bei gleicher Last die meisten Wdh. bzw. die längste Zeit.
    var lastTopSetText: String? {
        let last = (workoutExercises ?? [])
            .filter { $0.workout?.endedAt != nil }
            .sorted { ($0.workout?.startedAt ?? .distantPast) > ($1.workout?.startedAt ?? .distantPast) }
            .lazy
            .map { $0.loggedSets.filter { $0.type != .warmup && $0.participant == .user } }
            .first { !$0.isEmpty }
        guard let top = last?.max(by: { Self.rank($0.values) < Self.rank($1.values) }) else { return nil }
        return SetValuesFormat.describe(top.values, kind: kind, includesRIR: false)
    }

    private static func rank(_ values: SetValues) -> (Double, Double) {
        let load = (values.weight ?? 0) + (values.addedWeight ?? 0) - (values.assistWeight ?? 0)
        let amount = Double(values.reps ?? 0) + (values.durationSeconds ?? 0) + (values.distanceMeters ?? 0)
        return (load, amount)
    }
}
