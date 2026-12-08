import Domain
import SwiftUI

/// Griff, Band, Weste und Kipping eines Satzes als kurzer Text, z. B. „Weit · Band Rot · Kipping“ (CA-04, CA-06 bis CA-08).
public enum SetTechniqueFormat {
    /// Leer beim Standard (Standardgriff, sauber, ohne Band und Weste).
    public static func describe(_ technique: SetTechnique) -> String {
        var parts: [String] = []
        if let grip = technique.grip { parts.append(grip.displayName) }
        if let band = technique.band { parts.append(String(localized: "Band \(band.displayName)")) }
        if let load = technique.wornLoad { parts.append(load.displayName) }
        if technique.quality != .clean { parts.append(technique.quality.shortName) }
        return parts.joined(separator: " · ")
    }
}

public extension ResistanceBand {
    /// Farbe des Bands für Punkte und Kapseln.
    var color: Color {
        Color(hex: colorHex)
    }
}
