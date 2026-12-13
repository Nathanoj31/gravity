import SwiftUI

/// Grundfarbe der ganzen App (Einstellungen › Darstellung › Hintergrund), Design-Runde 4 Bereich 1.
///
/// Testphase vom 13.12.2026: Jonathan probiert OLED-Schwarz (1B) und Sonnenfinsternis (1F) aus und
/// entscheidet danach. Die Farben in `GravityColor` lesen den Wert direkt aus den UserDefaults
/// (wie `AccentChoice`); die App baut sich bei einem Wechsel über `.id` neu auf.
public enum BackdropTheme: String, CaseIterable, Identifiable, Sendable {
    /// Bisher: warmes Anthrazit.
    case graphite
    /// 1B: echtes Schwarz mit Sternen.
    case oled
    /// 1F: Schwarz mit Sternen und kleinem leuchtendem Ring oben rechts.
    case eclipse

    /// UserDefaults-Schlüssel der Einstellung (Standard: `oled`).
    public static let storageKey = "settings.backdropTheme"

    public static var current: BackdropTheme {
        UserDefaults.standard.string(forKey: storageKey).flatMap(BackdropTheme.init(rawValue:)) ?? .oled
    }

    public var id: String { rawValue }

    /// Name in den Einstellungen.
    public var title: String {
        switch self {
        case .graphite: String(localized: "Graphit (bisher)")
        case .oled: String(localized: "OLED-Schwarz")
        case .eclipse: String(localized: "Sonnenfinsternis")
        }
    }

    var background: Color {
        switch self {
        case .graphite: Color(hex: 0x1F2024)
        case .oled, .eclipse: .black
        }
    }

    var hero: Color {
        switch self {
        case .graphite: Color(hex: 0x292A30)
        case .oled, .eclipse: Color(hex: 0x0E0E10)
        }
    }

    var surface: Color {
        switch self {
        case .graphite: Color(hex: 0x33353C)
        case .oled, .eclipse: Color(hex: 0x1C1C1F)
        }
    }

    var surfaceElevated: Color {
        switch self {
        case .graphite: Color(hex: 0x3E4048)
        case .oled, .eclipse: Color(hex: 0x2A2A2F)
        }
    }

    /// Ob über dem Sternenhimmel der Ring der Sonnenfinsternis steht.
    var showsEclipse: Bool { self == .eclipse }
}

/// Kleiner leuchtender Ring wie eine Sonnenfinsternis (1F). Liegt nur auf Übersichten mit Sternen.
struct EclipseGlow: View {
    private let corona = Color(hex: 0xFFD2AA)

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [Color(hex: 0xFF783C).opacity(0.16), .clear],
                    center: .center, startRadius: 22, endRadius: 72
                ))
                .frame(width: 144, height: 144)
            Circle()
                .stroke(corona.opacity(0.45), lineWidth: 6)
                .frame(width: 46, height: 46)
                .blur(radius: 6)
            Circle()
                .stroke(corona.opacity(0.85), lineWidth: 1.5)
                .frame(width: 44, height: 44)
                .blur(radius: 0.8)
            Circle()
                .fill(.black)
                .frame(width: 42, height: 42)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
