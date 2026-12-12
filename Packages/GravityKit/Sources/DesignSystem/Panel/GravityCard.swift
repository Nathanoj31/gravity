import SwiftUI

/// Ebene 2 des Karten-Systems (docs/design-system.md, Abschnitt „Flächen“): ein eigenständiges Objekt,
/// das man öffnet oder startet, z. B. ein Plan, ein Training im Verlauf oder eine Übung im Training.
///
/// Mehrere Karten stehen mit `GravitySpacing.tileGap` Abstand untereinander (`GravityCardStack`).
/// Zusammengehörige Werte gleicher Art (Einstellungen, Listen) gehören dagegen in ein Panel mit
/// feinen Linien (Ebene 1: `GravityPanel`); Kennzahlen mit Diagramm in einzelne Kacheln (`TileGrid`).
public struct GravityCard<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            content
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelSurface()
    }
}

/// Karten (Ebene 2) untereinander mit dem einheitlichen Abstand.
public struct GravityCardStack<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.tileGap) {
            content
        }
    }
}

#Preview {
    GravityCardStack {
        GravityCard {
            Text("Push").font(.gravity(.headline))
            Text("6 Übungen · zuletzt vor 3 Tagen").foregroundStyle(GravityColor.textSecondary)
        }
        GravityCard {
            Text("Pull").font(.gravity(.headline))
            Text("5 Übungen · zuletzt vor 5 Tagen").foregroundStyle(GravityColor.textSecondary)
        }
    }
    .padding()
    .background(GravityColor.background)
    .gravityTheme()
}
