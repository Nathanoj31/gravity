import SwiftUI

/// Wählbare Akzentfarben (SE-02). Standard ist Rot `#FF3030`.
public enum AccentChoice: String, CaseIterable, Identifiable, Sendable {
    case red
    case orange
    case yellow
    case green
    case teal
    case blue
    case purple
    case pink

    public static let storageKey = "settings.accent"

    public var id: Self { self }

    public static var current: AccentChoice {
        UserDefaults.standard.string(forKey: storageKey).flatMap(AccentChoice.init(rawValue:)) ?? .red
    }

    public var color: Color {
        switch self {
        case .red: Color(hex: 0xFF3030)
        case .orange: Color(hex: 0xFF8A00)
        case .yellow: Color(hex: 0xFFD60A)
        case .green: Color(hex: 0x30D158)
        case .teal: Color(hex: 0x40C8E0)
        case .blue: Color(hex: 0x0A84FF)
        case .purple: Color(hex: 0xBF5AF2)
        case .pink: Color(hex: 0xFF375F)
        }
    }

    public var name: String {
        switch self {
        case .red: String(localized: "Rot")
        case .orange: String(localized: "Orange")
        case .yellow: String(localized: "Gelb")
        case .green: String(localized: "Grün")
        case .teal: String(localized: "Türkis")
        case .blue: String(localized: "Blau")
        case .purple: String(localized: "Lila")
        case .pink: String(localized: "Pink")
        }
    }
}
