import SwiftUI

public extension GravityColor.Data {
    /// Puls und Ruhepuls.
    static var heartRate: Color { Color(hex: 0xEE7E8A) }
    /// Aktive Energie (kcal) aus Apple Health.
    static var energy: Color { Color(hex: 0xA9CF7A) }
    /// Protein aus Apple Health (Ernährung).
    static var protein: Color { Color(hex: 0xE6C35C) }
    /// Schlaf aus Apple Health.
    static var sleep: Color { Color(hex: 0x7C83FD) }

    /// Pulszonen 1 bis 5: von ruhigem Hellblau bis Rot, wie bei Bevel; gedämpfte Töne passend zur Palette.
    static var heartRateZones: [Color] {
        [
            Color(hex: 0xB7CCEB),
            Color(hex: 0x6686F3),
            Color(hex: 0x7BC290),
            Color(hex: 0xF2A842),
            Color(hex: 0xEA4B46),
        ]
    }
}
