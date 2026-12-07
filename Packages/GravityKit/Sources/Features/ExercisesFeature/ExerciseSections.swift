import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Übungsliste mit Favoriten oben und Suche (EX-04). Wird von der Übungsübersicht und
/// der Auswahl im Training gemeinsam genutzt, damit beide gleich aussehen.
struct ExerciseSections<Row: View>: View {
    let exercises: [Exercise]
    let query: String
    @ViewBuilder let row: (Exercise) -> Row

    var body: some View {
        let matches = exercises.filter { TextSearch.matches($0.name, query: query) }
        let favorites = matches.filter(\.isFavorite)

        if matches.isEmpty {
            PanelEmptyState(
                "Keine Treffer",
                message: String(localized: "Für „\(query)“ gibt es keine Übung."),
                systemImage: "magnifyingglass",
                isFramed: false
            )
            .listRowBackground(Color.clear)
        }
        if !favorites.isEmpty {
            Section("Favoriten") {
                ForEach(favorites) { row($0) }
            }
        }
        if !matches.isEmpty {
            Section(favorites.isEmpty ? "Übungen" : "Alle Übungen") {
                ForEach(matches) { row($0) }
            }
        }
    }
}

/// Eine Zeile mit Vorschaubild, Name, Typ und Favoriten-Stern.
struct ExerciseRow: View {
    let exercise: Exercise

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            ExerciseThumbnail(
                primary: exercise.muscles(.primary),
                secondary: exercise.muscles(.secondary),
                kind: exercise.kind,
                size: 40
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.name)
                    .font(.body.weight(.medium))
                    .foregroundStyle(GravityColor.textPrimary)
                Text(exercise.subtitle)
                    .font(.footnote)
                    .foregroundStyle(GravityColor.textSecondary)
            }
            Spacer(minLength: 0)
            if exercise.isFavorite {
                Image(systemName: "star.fill")
                    .foregroundStyle(GravityColor.warning)
                    .accessibilityLabel("Favorit")
            }
        }
        .contentShape(.rect)
    }
}

extension Exercise {
    /// Kurzbeschreibung wie „Langhantel · Gewicht × Wdh. · einseitig“.
    var subtitle: String {
        var parts = [equipment.displayName, kind.displayName]
        if isUnilateral {
            parts.append(String(localized: "einseitig"))
        }
        return parts.joined(separator: " · ")
    }
}
