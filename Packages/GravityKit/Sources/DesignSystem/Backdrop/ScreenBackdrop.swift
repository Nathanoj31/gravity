import SwiftUI

/// Hintergrund einer ganzen Seite.
///
/// Alle Seiten folgen der Einstellung „Sternenhimmel“: an = überall Sterne, aus = nirgends (auch nicht bei Skills).
/// Die Fälle beschreiben nur noch die Art der Seite.
public enum ScreenBackdrop: Sendable, Hashable {
    /// Übersichten wie Tab-Startseiten.
    case overview
    /// Skill-Baum, Ziele, Abzeichen.
    case starField
    /// Formulare und Detailseiten.
    case plain

    /// UserDefaults-Schlüssel der Einstellung „Sternenhimmel“ (Standard: an).
    public static let starFieldSettingKey = "settings.starFieldLook"

    /// Ob dieser Hintergrund bei der aktuellen Einstellung Sterne zeigt. Seit 13.12.2026 (Jonathans Wunsch)
    /// überall oder nirgends: Die Einstellung gilt für alle Seiten, auch Skills und Detailseiten.
    public func showsStars(setting: Bool) -> Bool {
        setting
    }
}

public extension EnvironmentValues {
    /// Einstellung „Sternenhimmel“: überall Sterne (an) oder nirgends (aus).
    /// Setzt die App einmal oben aus `ScreenBackdrop.starFieldSettingKey`.
    @Entry var showsStarField: Bool = true
}

/// Zeichnet einen `ScreenBackdrop` bis unter die Ränder des Bildschirms.
public struct ScreenBackground: View {
    private let backdrop: ScreenBackdrop
    @Environment(\.showsStarField) private var showsStarField

    public init(_ backdrop: ScreenBackdrop) {
        self.backdrop = backdrop
    }

    public var body: some View {
        ZStack {
            GravityColor.background
            if backdrop.showsStars(setting: showsStarField) {
                StarField()
                    .transition(.opacity)
            }
        }
        .ignoresSafeArea()
    }
}

public extension View {
    /// Legt den Seitenhintergrund hinter den Inhalt, z. B. hinter eine eigene `ScrollView` oder `List`.
    func screenBackground(_ backdrop: ScreenBackdrop = .overview) -> some View {
        background { ScreenBackground(backdrop) }
    }
}
