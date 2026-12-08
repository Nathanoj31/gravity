import SwiftUI

/// Grauer Platzhalter für Text, Zahlen oder Bilder, solange Daten laden.
/// Grundbaustein aller Skeletons (docs/design-system.md, Abschnitt „Laden und Skeletons“).
public struct SkeletonBlock: View {
    /// Füllung aller Platzhalter: hebt sich leicht von Hintergrund und Panel ab.
    public static var fill: Color { .white.opacity(0.06) }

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
    /// Lässt einen hellen Streifen über die Platzhalter laufen, damit man sieht, dass etwas lädt.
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

    @ViewBuilder
    func body(content: Content) -> some View {
        if isActive && !reduceMotion {
            content
                .overlay {
                    TimelineView(.animation) { timeline in
                        let period = 1.4
                        let phase = CGFloat(timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period)
                        GeometryReader { proxy in
                            let width = proxy.size.width
                            LinearGradient(
                                colors: [.clear, .white.opacity(0.07), .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(width: width * 0.6)
                            .offset(x: -width * 0.6 + phase * width * 1.6)
                        }
                    }
                    .mask { content }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
        } else {
            content
        }
    }
}
