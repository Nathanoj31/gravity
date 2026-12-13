import SwiftUI

/// Hintergrund einer ganzen Seite.
///
/// Übersichtsseiten (Tab-Startseiten, Übungen, Bibliothek) nutzen `.overview`: je nach Einstellung
/// „Sternenhimmel“ liegen sie auf dem Sternenhimmel des Skill-Baums (Kopfbereich direkt darauf) oder
/// im vorherigen Look mit heller Kopf-Fläche. Detailseiten und Formulare bleiben immer einfarbig.
public enum ScreenBackdrop: Sendable, Hashable {
    /// Folgt der Einstellung `showsStarField` (Einstellungen › Darstellung).
    case overview
    /// Immer Sternenhimmel, z. B. der Skill-Baum.
    case starField
    /// Nur das Anthrazit, z. B. für Formulare und Detailseiten.
    case plain

    /// UserDefaults-Schlüssel der Einstellung „Sternenhimmel“ (Standard: an).
    public static let starFieldSettingKey = "settings.starFieldLook"

    /// Ob dieser Hintergrund bei der aktuellen Einstellung Sterne zeigt.
    public func showsStars(setting: Bool) -> Bool {
        switch self {
        case .overview: setting
        case .starField: true
        case .plain: false
        }
    }
}

public extension EnvironmentValues {
    /// Einstellung „Sternenhimmel“: Übersichten im Skills-Look (an) oder im Look davor (aus).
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
                if BackdropTheme.current.showsEclipse {
                    EclipseGlow()
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(.top, 104)
                        .padding(.trailing, 6)
                }
            }
        }
        .ignoresSafeArea()
    }
}

public extension View {
    /// Zeigt diese Seite immer im Skills-Look, egal was unter Einstellungen › Darstellung gewählt ist:
    /// Sternenhimmel und die passenden Panel-Flächen. Für Skills, Ziele und Abzeichen.
    /// Gilt nur für den Inhalt darunter, nicht für Seiten, die von hier aus geöffnet werden.
    func starFieldLook(_ isForced: Bool = true) -> some View {
        transformEnvironment(\.showsStarField) { value in
            if isForced { value = true }
        }
    }

    /// Legt den Seitenhintergrund hinter den Inhalt, z. B. hinter eine eigene `ScrollView` oder `List`.
    func screenBackground(_ backdrop: ScreenBackdrop = .overview) -> some View {
        background { ScreenBackground(backdrop) }
    }
}
