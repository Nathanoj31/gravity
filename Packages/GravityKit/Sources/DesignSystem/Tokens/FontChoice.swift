import CoreText
import SwiftUI

/// Schriftart der App (Einstellungen › Darstellung › Schrift).
///
/// Testphase vom 12.12.2026: Jonathan vergleicht SF Pro (System) mit Space Grotesk.
/// Alle Texte holen ihre Schrift über `Font.gravity(_:)` bzw. `Font.gravity(size:weight:)`;
/// die App baut ihre Ansichten neu auf, wenn sich die Wahl ändert (`.id` in `GravityApp`).
public enum FontChoice: String, CaseIterable, Identifiable, Sendable {
    /// SF Pro, die Systemschrift.
    case system
    /// Space Grotesk (SIL Open Font License 1.1, Resources/Fonts/OFL.txt).
    case spaceGrotesk

    /// UserDefaults-Schlüssel der Einstellung (Standard: `system`).
    public static let storageKey = "settings.fontChoice"

    public var id: String { rawValue }

    /// Name in den Einstellungen.
    public var title: String {
        switch self {
        case .system: String(localized: "System (SF Pro)")
        case .spaceGrotesk: "Space Grotesk"
        }
    }

    /// Aktuelle Wahl aus den Einstellungen.
    public static var current: FontChoice {
        UserDefaults.standard.string(forKey: storageKey).flatMap(FontChoice.init(rawValue:)) ?? .system
    }
}

/// Lädt die mitgelieferten Schriftdateien einmal in den Prozess.
enum GravityFontRegistry {
    /// Familienname aller Space-Grotesk-Schnitte.
    static let spaceGroteskFamily = "Space Grotesk"

    /// Space Grotesk läuft etwas breiter als SF Pro; leicht kleiner wirkt es gleich groß und schneidet nicht ab.
    static let spaceGroteskScale: CGFloat = 0.95

    /// Registriert beim ersten Zugriff alle .ttf aus Resources/Fonts.
    static let isRegistered: Bool = {
        guard let folder = Bundle.module.url(forResource: "Fonts", withExtension: nil),
              let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        else { return false }
        let fonts = files.filter { $0.pathExtension == "ttf" }
        for url in fonts {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        return !fonts.isEmpty
    }()
}

public extension Font {
    /// Textstil in der gewählten Schrift, z. B. `.font(.gravity(.headline))` statt `.font(.headline)`.
    /// Skaliert wie der Systemstil mit Dynamic Type (NF-10).
    /// `design: .rounded` gilt nur für SF Pro; Space Grotesk ersetzt es (Zahlen sollen gerade in der eigenen Schrift stehen).
    static func gravity(_ style: Font.TextStyle, design: Font.Design? = nil) -> Font {
        guard usesSpaceGrotesk(design: design) else {
            return .system(style, design: design)
        }
        let font = Font.custom(
            GravityFontRegistry.spaceGroteskFamily,
            size: style.defaultPointSize * GravityFontRegistry.spaceGroteskScale,
            relativeTo: style
        )
        // `.headline` ist im System halbfett; die eigene Schrift braucht das ausdrücklich.
        return style == .headline ? font.weight(.semibold) : font
    }

    /// Feste Größe in der gewählten Schrift, z. B. große Werte oder der Timer.
    /// `design: .monospaced` oder `.serif` bleibt bewusst die Systemschrift.
    static func gravity(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design? = nil) -> Font {
        guard usesSpaceGrotesk(design: design) else {
            return .system(size: size, weight: weight, design: design)
        }
        return Font.custom(GravityFontRegistry.spaceGroteskFamily, fixedSize: size * GravityFontRegistry.spaceGroteskScale)
            .weight(weight)
    }

    private static func usesSpaceGrotesk(design: Font.Design?) -> Bool {
        guard FontChoice.current == .spaceGrotesk, GravityFontRegistry.isRegistered else { return false }
        return design == nil || design == .default || design == .rounded
    }
}

extension Font.TextStyle {
    /// Standardgröße des Stils bei normaler Textgröße (Apple Human Interface Guidelines, iOS).
    var defaultPointSize: CGFloat {
        switch self {
        case .largeTitle: 34
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .headline, .body: 17
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        case .caption: 12
        case .caption2: 11
        @unknown default: 17
        }
    }
}

#if os(iOS)
import UIKit

public extension FontChoice {
    /// Überträgt die Wahl auf die Titel der Navigationsleisten (UIKit). Gilt für Leisten, die danach
    /// entstehen; die App baut ihre Ansichten beim Umschalten ohnehin neu auf.
    @MainActor
    func applyToNavigationBars() {
        let appearance = UINavigationBar.appearance()
        guard self == .spaceGrotesk, GravityFontRegistry.isRegistered,
              let large = UIFont(name: "SpaceGrotesk-Bold", size: 34 * GravityFontRegistry.spaceGroteskScale),
              let inline = UIFont(name: "SpaceGrotesk-SemiBold", size: 17 * GravityFontRegistry.spaceGroteskScale)
        else {
            appearance.largeTitleTextAttributes = nil
            appearance.titleTextAttributes = nil
            return
        }
        appearance.largeTitleTextAttributes = [.font: UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: large)]
        appearance.titleTextAttributes = [.font: UIFontMetrics(forTextStyle: .headline).scaledFont(for: inline)]
    }
}
#endif
