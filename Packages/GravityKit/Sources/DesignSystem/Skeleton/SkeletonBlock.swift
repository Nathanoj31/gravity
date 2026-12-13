import SwiftUI

/// Heller Platzhalter-Strich für Text, Zahlen oder Bilder, solange Daten laden.
/// Grundbaustein aller Skeletons (docs/design-system.md, Abschnitt „Laden und Skeletons“).
public struct SkeletonBlock: View {
    /// Füllung aller Platzhalter: hebt sich leicht von Hintergrund und Panel ab.
    public static var fill: Color { .white.opacity(0.1) }

    private let width: CGFloat?
    private let height: CGFloat
    private let radius: CGFloat

    /// - Parameters:
    ///   - width: Feste Breite oder `nil` für die volle verfügbare Breite.
    ///   - height: Höhe, für Textzeilen etwa die Schriftgröße.
    ///   - radius: Eckenradius; Text 6, Symbole und Knöpfe größer.
    public init(width: CGFloat? = nil, height: CGFloat, radius: CGFloat = 6) {
        self.width = width
        self.height = height
        self.radius = radius
    }

    public var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(Self.fill)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .accessibilityHidden(true)
    }
}

/// Runder Platzhalter, z. B. für Symbole oder Profilbilder.
public struct SkeletonCircle: View {
    private let size: CGFloat

    public init(size: CGFloat) {
        self.size = size
    }

    public var body: some View {
        Circle()
            .fill(SkeletonBlock.fill)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

// MARK: - Schimmer

public extension View {
    /// Lässt die Platzhalter sanft pulsieren, damit man sieht, dass etwas lädt.
    /// Bei „Bewegung reduzieren“ bleibt es ruhig.
    func skeletonShimmer(isActive: Bool = true) -> some View {
        modifier(SkeletonShimmer(isActive: isActive))
    }

    /// Zeigt den Inhalt als Platzhalter (graue Balken statt Text) mit Schimmer, solange `isLoading` gilt.
    /// Für einzelne Bereiche, deren Daten später kommen, z. B. Werte aus Apple Health.
    func skeleton(_ isLoading: Bool) -> some View {
        redacted(reason: isLoading ? .placeholder : [])
            .skeletonShimmer(isActive: isLoading)
            .allowsHitTesting(!isLoading)
    }
}

private struct SkeletonShimmer: ViewModifier {
    let isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Dauer eines Atemzugs der Platzhalter in Sekunden.
    private static let period = 1.4

    @ViewBuilder
    func body(content: Content) -> some View {
        if isActive && !reduceMotion {
            // Platzhalter pulsieren ruhig (Runde 5, Wahl 6B), statt dass ein Streifen darüberläuft.
            TimelineView(.animation) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate
                let wave = 0.5 + 0.5 * sin(time * 2 * .pi / Self.period)
                content.opacity(0.45 + 0.55 * wave)
            }
        } else {
            content
        }
    }
}
