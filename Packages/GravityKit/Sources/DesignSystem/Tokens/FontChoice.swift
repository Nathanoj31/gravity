import CoreText
import SwiftUI

/// Schriftart der App (Einstellungen › Darstellung › Schrift).
///
/// Testphase seit 12.12.2026: Jonathan vergleicht SF Pro (System), Space Grotesk und Sora (Runde 4, 2C).
/// Alle Texte holen ihre Schrift über `Font.gravity(_:weight:)` bzw. `Font.gravity(size:weight:)`;
/// die App baut ihre Ansichten neu auf, wenn sich die Wahl ändert (`.id` in `GravityApp`).
public enum FontChoice: String, CaseIterable, Identifiable, Sendable {
    /// SF Pro, die Systemschrift.
    case system
    /// Space Grotesk (SIL Open Font License 1.1, Resources/Fonts/OFL.txt).
    case spaceGrotesk
    /// Sora (SIL Open Font License 1.1, Resources/Fonts/OFL-Sora.txt).
    case sora

    /// UserDefaults-Schlüssel der Einstellung (Standard: `sora`).
    public static let storageKey = "settings.fontChoice"

    public var id: String { rawValue }

    /// Name in den Einstellungen.
    public var title: String {
        switch self {
        case .system: String(localized: "System (SF Pro)")
        case .spaceGrotesk: "Space Grotesk"
        case .sora: "Sora"
        }
    }

    /// Aktuelle Wahl aus den Einstellungen.
    public static var current: FontChoice {
        UserDefaults.standard.string(forKey: storageKey).flatMap(FontChoice.init(rawValue:)) ?? .sora
    }

    /// Anfang der PostScript-Namen der mitgelieferten Schnitte, `nil` für die Systemschrift.
    var postScriptFamily: String? {
        switch self {
        case .system: nil
        case .spaceGrotesk: "SpaceGrotesk"
        case .sora: "Sora"
        }
    }

    /// Eigene Schriften laufen breiter als SF Pro; leicht kleiner wirken sie gleich groß und schneiden nicht ab.
    var scale: CGFloat {
        switch self {
        case .system: 1
        case .spaceGrotesk: 0.95
        case .sora: 0.9
        }
    }

    /// Ob die Schrift geladen ist und benutzt werden kann (wird in den Einstellungen angezeigt).
    public var isAvailable: Bool {
        guard let family = postScriptFamily else { return true }
        return GravityFontRegistry.isRegistered(family: family)
    }

    /// PostScript-Name des Schnitts, der `weight` am nächsten kommt.
    func postScriptName(_ weight: Font.Weight) -> String? {
        postScriptFamily.map { "\($0)-\(FontFace(weight).rawValue)" }
    }

    /// Mitgelieferte Schrift, die gerade gilt, sonst `nil` (Systemschrift oder Datei fehlt).
    static var activeCustom: FontChoice? {
        let choice = current
        return choice.postScriptFamily != nil && choice.isAvailable ? choice : nil
    }
}

/// Lädt die mitgelieferten Schriftdateien einmal in den Prozess.
public enum GravityFontRegistry {
    /// Familien, die nach dem Registrieren unter ihrem PostScript-Namen gefunden werden. Wird einmal beim
    /// ersten Zugriff berechnet, weil jede Textzeile beim Zeichnen nachfragt.
    private static let availableFamilies: Set<String> = {
        let bundle = Bundle.module
        let urls = (bundle.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts") ?? [])
            + (bundle.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [])
        for url in urls {
            // Schlägt fehl, wenn die Datei schon registriert ist; das ist in Ordnung.
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        // Fehlt eine Schrift, liefert CoreText eine Ersatzschrift mit anderem Namen.
        let families = FontChoice.allCases.compactMap(\.postScriptFamily).filter { family in
            let name = "\(family)-\(FontFace.regular.rawValue)"
            let font = CTFontCreateWithName(name as CFString, 12, nil)
            return (CTFontCopyPostScriptName(font) as String) == name
        }
        return Set(families)
    }()

    static func isRegistered(family: String) -> Bool {
        availableFamilies.contains(family)
    }
}

/// Schnitte der mitgelieferten Schriften (Endung des PostScript-Namens). Die Schnitte werden direkt
/// angesprochen, weil `.weight(_:)` bei eigenen Schriften nicht zuverlässig den passenden Schnitt wählt.
enum FontFace: String {
    case light = "Light"
    case regular = "Regular"
    case medium = "Medium"
    case semibold = "SemiBold"
    case bold = "Bold"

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
    /// Gewicht immer hier übergeben, nicht mit `.weight(_:)` anhängen, sonst bleibt die eigene Schrift normal.
    /// `design: .rounded` gilt nur für SF Pro; eigene Schriften ersetzen es.
    static func gravity(_ style: Font.TextStyle, weight: Font.Weight? = nil, design: Font.Design? = nil) -> Font {
        guard let choice = customChoice(design: design),
              // `.headline` ist im System halbfett; die eigene Schrift braucht das ausdrücklich.
              let name = choice.postScriptName(weight ?? (style == .headline ? .semibold : .regular))
        else {
            let font = Font.system(style, design: design)
            return weight.map { font.weight($0) } ?? font
        }
        return Font.custom(name, size: style.defaultPointSize * choice.scale, relativeTo: style)
    }

    /// Feste Größe in der gewählten Schrift, z. B. große Werte oder der Timer.
    /// `design: .monospaced` oder `.serif` bleibt bewusst die Systemschrift.
    static func gravity(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design? = nil) -> Font {
        guard let choice = customChoice(design: design), let name = choice.postScriptName(weight) else {
            return .system(size: size, weight: weight, design: design)
        }
        return Font.custom(name, fixedSize: size * choice.scale)
    }

    private static func customChoice(design: Font.Design?) -> FontChoice? {
        guard design == nil || design == .default || design == .rounded else { return nil }
        return FontChoice.activeCustom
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
        guard isAvailable,
              let largeName = postScriptName(.bold), let inlineName = postScriptName(.semibold),
              let large = UIFont(name: largeName, size: 34 * scale),
              let inline = UIFont(name: inlineName, size: 17 * scale)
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
