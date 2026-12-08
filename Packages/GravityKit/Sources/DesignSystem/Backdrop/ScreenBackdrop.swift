import SwiftUI

/// Hintergrund einer ganzen Seite.
///
/// Übersichtsseiten (Tab-Startseiten, Übungen, Skills) liegen auf dem Sternenhimmel; ihr Kopfbereich
/// steht direkt darauf, ohne graue Fläche. Detailseiten und Formulare bleiben ruhig einfarbig.
public enum ScreenBackdrop: Sendable {
    /// Anthrazit mit feinem Sternenhimmel (Weltraum-Look).
    case starField
    /// Nur das Anthrazit, z. B. für Formulare und Detailseiten.
    case plain

    /// Hintergrund aller Übersichten (`GravityScreen`, Übungen, Bibliothek, Skeletons).
    /// Zurück zum Look vor dem Skills-Look (graue Kopf-Fläche, kein Sternenhimmel): hier `.plain` eintragen.
    public static let overview: ScreenBackdrop = .starField
}

/// Zeichnet einen `ScreenBackdrop` bis unter die Ränder des Bildschirms.
public struct ScreenBackground: View {
    private let backdrop: ScreenBackdrop

    public init(_ backdrop: ScreenBackdrop) {
        self.backdrop = backdrop
    }

    public var body: some View {
        ZStack {
            GravityColor.background
            if backdrop == .starField {
                StarField()
            }
        }
        .ignoresSafeArea()
    }
}

public extension View {
    /// Legt den Seitenhintergrund hinter den Inhalt, z. B. hinter eine eigene `ScrollView` oder `List`.
    func screenBackground(_ backdrop: ScreenBackdrop = .starField) -> some View {
        background { ScreenBackground(backdrop) }
    }
}
