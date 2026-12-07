import SwiftUI

public extension GravityColor.Data {
    /// Puls und Ruhepuls.
    static var heartRate: Color { Color(hex: 0xFF6482) }
    /// Aktive Energie (kcal) aus Apple Health.
    static var energy: Color { Color(hex: 0xB4E05A) }

    /// Pulszonen 1 bis 5: von ruhigem Hellblau bis Rot, wie bei Bevel und Apple Fitness.
    static var heartRateZones: [Color] {
        [
            Color(hex: 0xB7CCEB),
            Color(hex: 0x5E8BF7),
            Color(hex: 0x63C784),
            Color(hex: 0xF2A43A),
            Color(hex: 0xFF5A4E),
        ]
    }
}
