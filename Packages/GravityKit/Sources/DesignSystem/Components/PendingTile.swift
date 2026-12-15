import SwiftUI

/// Kachel, für die es noch keine Daten gibt (Design-Review 15.12.2026, Variante 5C).
/// Statt „–“ sagt sie, ab wann es losgeht („Noch 3 Trainings“, „Ab 1. Januar“), und zeigt mit einem
/// weißen Balken, wie weit es bis dahin ist. Gleiche Fläche und Höhe wie `GravityTile`.
public struct PendingTile: View {
    private let title: String
    private let headline: String
    private let detail: String?
    private let progress: Double
    private let showsDisclosure: Bool

    /// - Parameters:
    ///   - title: Titel der Kachel, wie sie mit Daten heißt („Muskel-Balance“).
    ///   - headline: Was noch fehlt oder ab wann es losgeht („Noch 3 Trainings“).
    ///   - detail: Was man dann sieht („dann siehst du Push zu Pull“).
    ///   - progress: Weg bis zur fertigen Kachel, 0 bis 1.
    public init(title: String, headline: String, detail: String? = nil, progress: Double, showsDisclosure: Bool = true) {
        self.title = title
        self.headline = headline
        self.detail = detail
        self.progress = min(max(progress, 0), 1)
        self.showsDisclosure = showsDisclosure
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(GravityFont.tileTitle)
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: GravitySpacing.xxSmall)
                if showsDisclosure {
                    Image(systemName: "arrow.right")
                        .font(.gravity(.subheadline, weight: .medium))
                        .foregroundStyle(GravityColor.textTertiary)
                        .accessibilityHidden(true)
                }
            }
            Text(headline)
                .font(.gravity(.subheadline, weight: .semibold))
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, GravitySpacing.xxSmall)
            if let detail {
                Text(detail)
                    .font(GravityFont.tileSubtitle)
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: GravitySpacing.small)
            MiniProgressBar(fraction: progress, color: GravityColor.textPrimary.opacity(0.6), height: 5)
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity, minHeight: GravityTileMetrics.minHeight, alignment: .topLeading)
        .panelSurface()
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    TileGrid {
        PendingTile(title: "Muskel-Balance", headline: "Noch 3 Trainings", detail: "dann siehst du Push zu Pull", progress: 0.25)
        PendingTile(title: "Vergleich", headline: "Ab 1. Januar", detail: "Monat gegen Vormonat", progress: 0.5)
    }
    .padding()
    .background(GravityColor.background)
    .gravityTheme()
}
