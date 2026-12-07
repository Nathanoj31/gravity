import SwiftUI

/// Formular im Gravity-Look: System-`Form` mit Bedienelementen wie Datum, Auswahl oder Texteingabe,
/// aber mit dunklem Graphit-Hintergrund, Zeilen auf Panel-Fläche, feinen Linien und weißen
/// Abschnittstiteln wie bei `GravityPanel`.
///
/// Für Sheets mit vielen Eingaben, wo eigene Panels die Systemsteuerung nur nachbauen würden.
public struct GravityForm<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        Form {
            content
                .listRowBackground(GravityColor.surface)
                .listRowSeparatorTint(GravityColor.hairline)
                .headerProminence(.increased)
        }
        .scrollContentBackground(.hidden)
        .background(GravityColor.background)
        .listSectionSpacing(GravitySpacing.large)
    }
}

/// Liste im selben Look wie `GravityForm`, z. B. zum Sortieren mit `onMove` oder für Wisch-Aktionen.
public struct GravityList<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        List {
            content
                .listRowBackground(GravityColor.surface)
                .listRowSeparatorTint(GravityColor.hairline)
                .headerProminence(.increased)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .floatingControlsInset()
        .background(GravityColor.background)
        .listSectionSpacing(GravitySpacing.large)
    }
}

public extension View {
    /// Einheitlicher Rahmen für Sheets: Graphit-Hintergrund und Gravity-Theme.
    func gravitySheet() -> some View {
        self
            .presentationBackground(GravityColor.background)
            .presentationCornerRadius(GravityRadius.tile + 10)
            .gravityTheme()
    }

    /// Sheet mit Eingaben (Name, Wert, Datum …): immer in voller Höhe. Halbhohe Sheets lassen oben
    /// den Screen dahinter durchscheinen, was neben Textfeldern unruhig wirkt.
    func gravityFormSheet() -> some View {
        self
            .presentationDetents([.large])
            .gravitySheet()
    }
}
