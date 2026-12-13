import CoreText
import SwiftUI

/// Schrift der App: Sora (SIL Open Font License 1.1, Resources/Fonts/OFL.txt), gewählt am 13.12.2026 (Runde 4, 2C).
///
/// Alle Texte holen ihre Schrift über `Font.gravity(_:weight:)` bzw. `Font.gravity(size:weight:)`.
/// Fehlt die Datei, fällt alles auf SF Pro zurück.
public enum GravityTypeface {
    /// Anfang der PostScript-Namen der Schnitte.
    static let family = "Sora"

    /// Sora läuft breiter als SF Pro; leicht kleiner wirkt sie gleich groß und schneidet nicht ab.
    static let scale: CGFloat = 0.9

    /// Ob Sora geladen ist. Wird einmal beim ersten Zugriff geprüft, weil jede Textzeile beim Zeichnen nachfragt.
    public static let isAvailable: Bool = {
        let bundle = Bundle.module
        let urls = (bundle.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts") ?? [])
            + (bundle.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [])
        for url in urls {
            // Schlägt fehl, wenn die Datei schon registriert ist; das ist in Ordnung.
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        // Fehlt die Schrift, liefert CoreText eine Ersatzschrift mit anderem Namen.
        let name = postScriptName(.regular)
        let font = CTFontCreateWithName(name as CFString, 12, nil)
        return (CTFontCopyPostScriptName(font) as String) == name
    }()

    /// PostScript-Name des Schnitts, der `weight` am nächsten kommt, z. B. „Sora-SemiBold“.
    static func postScriptName(_ weight: Font.Weight) -> String {
        "\(family)-\(FontFace(weight).rawValue)"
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
    /// Textstil in Sora, z. B. `.font(.gravity(.headline, weight: .semibold))` statt
    /// `.font(.headline.weight(.semibold))`. Skaliert wie der Systemstil mit Dynamic Type (NF-10).
    /// Gewicht immer hier übergeben, nicht mit `.weight(_:)` anhängen, sonst bleibt der Schnitt normal.
    /// `design: .rounded` wird durch Sora ersetzt; `.monospaced` und `.serif` bleiben Systemschrift.
    static func gravity(_ style: Font.TextStyle, weight: Font.Weight? = nil, design: Font.Design? = nil) -> Font {
        guard usesTypeface(design: design) else {
            let font = Font.system(style, design: design)
            return weight.map { font.weight($0) } ?? font
        }
        // `.headline` ist im System halbfett; die eigene Schrift braucht das ausdrücklich.
        let name = GravityTypeface.postScriptName(weight ?? (style == .headline ? .semibold : .regular))
        return Font.custom(name, size: style.defaultPointSize * GravityTypeface.scale, relativeTo: style)
    }

    /// Feste Größe in Sora, z. B. große Werte oder der Timer.
    static func gravity(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design? = nil) -> Font {
        guard usesTypeface(design: design) else {
            return .system(size: size, weight: weight, design: design)
        }
        return Font.custom(GravityTypeface.postScriptName(weight), fixedSize: size * GravityTypeface.scale)
    }

    private static func usesTypeface(design: Font.Design?) -> Bool {
        guard GravityTypeface.isAvailable else { return false }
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

public extension GravityTypeface {
    /// Überträgt die Schrift auf die Titel der Navigationsleisten (UIKit). Einmal beim Start aufrufen.
    @MainActor
    static func applyToNavigationBars() {
        guard isAvailable,
              let large = UIFont(name: postScriptName(.bold), size: 34 * scale),
              let inline = UIFont(name: postScriptName(.semibold), size: 17 * scale)
        else { return }
        let appearance = UINavigationBar.appearance()
        appearance.largeTitleTextAttributes = [.font: UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: large)]
        appearance.titleTextAttributes = [.font: UIFontMetrics(forTextStyle: .headline).scaledFont(for: inline)]
    }
}
#endif
