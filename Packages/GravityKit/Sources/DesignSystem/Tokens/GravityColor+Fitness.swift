import SwiftUI

public extension GravityColor.Data {
    /// Puls und Ruhepuls.
    static var heartRate: Color { Color(hex: 0xFF4D6D) }
    /// Aktive Energie (kcal) aus Apple Health.
    static var energy: Color { Color(hex: 0xB8F536) }
    /// Protein aus Apple Health (Ernährung).
    static var protein: Color { Color(hex: 0xFFD23F) }
    /// Schlaf aus Apple Health.
    static var sleep: Color { Color(hex: 0x7C6BFF) }

    /// Pulszonen 1 bis 5: von ruhigem Hellblau bis Rot, in der Neon-Palette.
    static var heartRateZones: [Color] {
        [
            Color(hex: 0x9FE7FF),
            Color(hex: 0x5E6BFF),
            Color(hex: 0x00E08A),
            Color(hex: 0xFFB800),
            Color(hex: 0xFF3B3B),
        ]
    }
}
