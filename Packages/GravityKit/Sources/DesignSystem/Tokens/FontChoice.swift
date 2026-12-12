import CoreText
import SwiftUI

/// Schriftart der App (Einstellungen › Darstellung › Schrift).
///
/// Testphase vom 12.12.2026: Jonathan vergleicht SF Pro (System) mit Space Grotesk.
/// Alle Texte holen ihre Schrift über `Font.gravity(_:weight:)` bzw. `Font.gravity(size:weight:)`;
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
public enum GravityFontRegistry {
    /// Space Grotesk läuft etwas breiter als SF Pro; leicht kleiner wirkt es gleich groß und schneidet nicht ab.
    static let spaceGroteskScale: CGFloat = 0.95

    /// Ob Space Grotesk geladen ist und benutzt werden kann (wird in den Einstellungen angezeigt).
    public static var isSpaceGroteskAvailable: Bool { isRegistered }

    /// Registriert beim ersten Zugriff alle .ttf aus Resources/Fonts und prüft danach, ob iOS die Schrift
    /// unter ihrem PostScript-Namen findet.
    static let isRegistered: Bool = {
        let bundle = Bundle.module
        let urls = (bundle.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts") ?? [])
            + (bundle.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [])
        for url in urls {
            // Schlägt fehl, wenn die Datei schon registriert ist; das ist in Ordnung.
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        // Fehlt die Schrift, liefert CoreText eine Ersatzschrift mit anderem Namen.
        let name = SpaceGroteskFace.regular.rawValue
        let font = CTFontCreateWithName(name as CFString, 12, nil)
        return (CTFontCopyPostScriptName(font) as String) == name
    }()
}

/// Schnitte von Space Grotesk mit ihrem PostScript-Namen. Die Schnitte werden direkt angesprochen,
/// weil `.weight(_:)` bei eigenen Schriften nicht zuverlässig den passenden Schnitt wählt.
enum SpaceGroteskFace: String {
    case light = "SpaceGrotesk-Light"
    case regular = "SpaceGrotesk-Regular"
    case medium = "SpaceGrotesk-Medium"
    case semibold = "SpaceGrotesk-SemiBold"
    case bold = "SpaceGrotesk-Bold"

    init(_ weight: Font.Weight) {
        switch weight {
        case .ultraLight, .thin, .light: self = .light
        case .medium: self = .medium
        case .semibold: self = .semibold
        case .bold, .heavy, .black: self = .bold
        default: self = .regular
        }
    }
}

public extension Font {
    /// Textstil in der gewählten Schrift, z. B. `.font(.gravity(.headline, weight: .semibold))`
    /// statt `.font(.headline.weight(.semibold))`. Skaliert wie der Systemstil mit Dynamic Type (NF-10).
    /// Gewicht immer hier übergeben, nicht mit `.weight(_:)` anhängen, sonst bleibt Space Grotesk normal.
    /// `design: .rounded` gilt nur für SF Pro; Space Grotesk ersetzt es (Zahlen sollen gerade in der eigenen Schrift stehen).
    static func gravity(_ style: Font.TextStyle, weight: Font.Weight? = nil, design: Font.Design? = nil) -> Font {
        guard usesSpaceGrotesk(design: design) else {
            let font = Font.system(style, design: design)
            return weight.map { font.weight($0) } ?? font
        }
        // `.headline` ist im System halbfett; die eigene Schrift braucht das ausdrücklich.
        let face = SpaceGroteskFace(weight ?? (style == .headline ? .semibold : .regular))
        return Font.custom(face.rawValue, size: style.defaultPointSize * GravityFontRegistry.spaceGroteskScale, relativeTo: style)
    }

    /// Feste Größe in der gewählten Schrift, z. B. große Werte oder der Timer.
    /// `design: .monospaced` oder `.serif` bleibt bewusst die Systemschrift.
    static func gravity(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design? = nil) -> Font {
        guard usesSpaceGrotesk(design: design) else {
            return .system(size: size, weight: weight, design: design)
        }
        return Font.custom(SpaceGroteskFace(weight).rawValue, fixedSize: size * GravityFontRegistry.spaceGroteskScale)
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
              let large = UIFont(name: SpaceGroteskFace.bold.rawValue, size: 34 * GravityFontRegistry.spaceGroteskScale),
              let inline = UIFont(name: SpaceGroteskFace.semibold.rawValue, size: 17 * GravityFontRegistry.spaceGroteskScale)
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
