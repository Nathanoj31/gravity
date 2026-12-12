import Domain
import SwiftUI

/// Rundes Abzeichen (AN-16) mit Fortschrittsring (Variante 21A, 09.12.2026): erreicht voll in der Farbe
/// seines Bereichs, offen dunkel mit einem Ring in der Bereichsfarbe, der zeigt, wie weit es noch ist.
///
/// Bewusst ruhig: kein Glanz, kein Leuchten, keine Animation. Erreichte Abzeichen heben sich nur
/// durch Farbe ab.
public struct BadgeMedal: View {
    private let systemImage: String
    private let color: Color
    private let isAchieved: Bool
    private let progress: Double
    private let size: CGFloat

    /// - Parameters:
    ///   - color: Datenfarbe des Bereichs (`GravityColor.Data`).
    ///   - progress: Anteil am Ziel 0…1; nur bei offenen Abzeichen sichtbar.
    public init(systemImage: String, color: Color, isAchieved: Bool, progress: Double = 0, size: CGFloat = 60) {
        self.systemImage = systemImage
        self.color = color
        self.isAchieved = isAchieved
        self.progress = progress
        self.size = size
    }

    public var body: some View {
        let ring = max(size * 0.07, 3)
        ZStack {
            if isAchieved {
                Circle()
                    .fill(color)
                Circle()
                    .strokeBorder(color.opacity(0.25), lineWidth: ring)
                    .padding(-ring)
            } else {
                Circle()
                    .fill(GravityColor.background.opacity(0.85))
                Circle()
                    .strokeBorder(GravityColor.surfaceElevated, lineWidth: ring)
                if progress > 0 {
                    Circle()
                        .trim(from: 0, to: min(max(progress, 0), 1))
                        .stroke(color, style: StrokeStyle(lineWidth: ring, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(ring / 2)
                }
            }
            Image(systemName: systemImage)
                .font(.gravity(size: size * 0.38, weight: .semibold))
                .foregroundStyle(isAchieved ? GravityColor.background : GravityColor.textTertiary)
                .symbolRenderingMode(.monochrome)
        }
        .frame(width: size, height: size)
        // Platz für den äußeren Ring erreichter Abzeichen; offene bekommen denselben Rand, damit das Raster gleich bleibt.
        .padding(ring)
        .accessibilityHidden(true)
    }
}

#Preview {
    HStack(spacing: 16) {
        BadgeMedal(systemImage: "rosette", color: GravityColor.Data.strength, isAchieved: true)
        BadgeMedal(systemImage: "flame", color: GravityColor.Status.warning, isAchieved: false, progress: 0.6)
        BadgeMedal(systemImage: "figure.gymnastics", color: GravityColor.Data.records, isAchieved: false)
    }
    .padding()
    .background(GravityColor.background)
}

public extension MilestoneCategory {
    /// Farbe der Abzeichen eines Bereichs: Datenfarben wie bei den passenden Kacheln.
    var color: Color {
        switch self {
        case .trainings, .volume: GravityColor.Data.strength
        case .consistency: GravityColor.Status.warning
        case .records, .skills: GravityColor.Data.records
        }
    }
}
