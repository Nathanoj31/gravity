import Domain
import SwiftUI

/// Rundes Abzeichen (AN-16): erreicht in der Farbe seines Bereichs, offen grau mit feinem Fortschrittsring.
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
        ZStack {
            Circle()
                .fill(isAchieved ? color.opacity(0.16) : GravityColor.surfaceElevated.opacity(0.6))
            Circle()
                .strokeBorder(isAchieved ? color.opacity(0.7) : GravityColor.panelBorder, lineWidth: 1.5)
            if !isAchieved, progress > 0 {
                Circle()
                    .trim(from: 0, to: min(max(progress, 0), 1))
                    .stroke(GravityColor.textTertiary, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(1.25)
            }
            Image(systemName: systemImage)
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundStyle(isAchieved ? color : GravityColor.textTertiary)
                .symbolRenderingMode(.monochrome)
        }
        .frame(width: size, height: size)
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
