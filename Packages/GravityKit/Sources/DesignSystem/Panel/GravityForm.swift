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

    @Environment(\.surfaceStyle) private var surfaceStyle

    public var body: some View {
        Form {
            content
                .listRowBackground(surfaceStyle.showsFill ? GravityColor.surface : Color.clear)
                .listRowSeparatorTint(surfaceStyle.showsFill ? GravityColor.hairline : GravityColor.gridLine)
                .headerProminence(.increased)
        }
        .scrollContentBackground(.hidden)
        .background(GravityColor.background)
        .listSectionSpacing(GravitySpacing.large)
    }
}

/// Liste im selben Look wie `GravityForm`, z. B. zum Sortieren mit `onMove` oder für Wisch-Aktionen.
/// Als Übersicht (z. B. Übungen) mit `.overview` auf demselben Hintergrund wie `GravityScreen`;
/// Abschnittsköpfe dann mit `SectionTitle`, den Kopf mit `listHeaderRow()`.
public struct GravityList<Content: View>: View {
    private let backdrop: ScreenBackdrop
    private let content: Content
    @Environment(\.showsStarField) private var showsStarField
    @Environment(\.surfaceStyle) private var surfaceStyle

    public init(backdrop: ScreenBackdrop = .plain, @ViewBuilder content: () -> Content) {
        self.backdrop = backdrop
        self.content = content()
    }

    public var body: some View {
        List {
            content
                .listRowBackground(surfaceStyle.showsFill ? GravityColor.panelFill(showsStarField: showsStarField) : Color.clear)
                .listRowSeparatorTint(surfaceStyle.showsFill ? GravityColor.hairline : GravityColor.gridLine)
                .headerProminence(.increased)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .floatingControlsInset()
        .screenBackground(backdrop)
        .listSectionSpacing(GravitySpacing.large)
    }
}

public extension View {
    /// Zeile ohne Panel-Fläche und Linie, z. B. ein `HeroCount` oben in einer `GravityList`.
    /// Steht direkt auf dem Hintergrund und läuft bündig mit den Abschnittstiteln.
    func listHeaderRow() -> some View {
        self
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(
                top: GravitySpacing.xxSmall,
                leading: GravitySpacing.xxSmall,
                bottom: GravitySpacing.small,
                trailing: GravitySpacing.xxSmall
            ))
    }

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
