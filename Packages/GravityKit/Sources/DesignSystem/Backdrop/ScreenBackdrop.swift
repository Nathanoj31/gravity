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
    private let scrollOffset: CGFloat
    @Environment(\.showsStarField) private var showsStarField

    /// - Parameter scrollOffset: Wie weit der Inhalt davor gescrollt ist; die Sterne wandern mit.
    public init(_ backdrop: ScreenBackdrop, scrollOffset: CGFloat = 0) {
        self.backdrop = backdrop
        self.scrollOffset = scrollOffset
    }

    public var body: some View {
        ZStack {
            GravityColor.background
            if backdrop.showsStars(setting: showsStarField) {
                StarField(scrollOffset: scrollOffset)
                    .transition(.opacity)
            }
        }
        .ignoresSafeArea()
    }
}

public extension View {
    /// Legt den Seitenhintergrund hinter den Inhalt, z. B. hinter eine eigene `ScrollView` oder `List`.
    ///
    /// Direkt an die `ScrollView`/`List` hängen: Dann scrollt der Sternenhimmel mit dem Inhalt mit
    /// (ein Stern bleibt hinter demselben Text) und geht nach unten endlos weiter.
    func screenBackground(_ backdrop: ScreenBackdrop = .overview) -> some View {
        modifier(ScreenBackgroundModifier(backdrop: backdrop))
    }
}

/// Merkt sich, wie weit gescrollt ist, und gibt das an die Sterne weiter. Nur mit Sternen, sonst
/// würde jede Scroll-Bewegung die Seite unnötig neu auswerten.
private struct ScreenBackgroundModifier: ViewModifier {
    let backdrop: ScreenBackdrop
    @Environment(\.showsStarField) private var showsStarField
    @State private var scrollOffset: CGFloat = 0

    func body(content: Content) -> some View {
        let tracksScroll = backdrop.showsStars(setting: showsStarField)
        content
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                tracksScroll ? geometry.contentOffset.y + geometry.contentInsets.top : 0
            } action: { _, newValue in
                scrollOffset = newValue
            }
            .background { ScreenBackground(backdrop, scrollOffset: scrollOffset) }
    }
}
