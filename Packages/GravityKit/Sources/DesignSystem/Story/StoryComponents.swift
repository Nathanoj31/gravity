import SwiftUI

/// Farben einer Story-Seite (Gravity Wrapped, Wochen-Rückblick): kräftige Vollflächen statt Karten,
/// damit jede Seite wie ein eigenes Poster wirkt.
public struct StoryTheme: Hashable, Sendable {
    /// Vollflächige Hintergrundfarbe der Seite.
    public let background: Color
    /// Schrift- und Grafikfarbe auf dem Hintergrund.
    public let ink: Color
    /// Zweitfarbe für Formen im Hintergrund.
    public let shape: Color

    public init(background: Color, ink: Color, shape: Color) {
        self.background = background
        self.ink = ink
        self.shape = shape
    }

    public static let red = Self(background: Color(hex: 0xFF3030), ink: .white, shape: Color(hex: 0xFF8A3D))
    public static let violet = Self(background: Color(hex: 0x6A35E8), ink: .white, shape: Color(hex: 0xFF4FA3))
    public static let blue = Self(background: Color(hex: 0x2B54F0), ink: .white, shape: Color(hex: 0x6DE3F2))
    public static let orange = Self(background: Color(hex: 0xFF7A1A), ink: Color(hex: 0x1A0E05), shape: Color(hex: 0xFFD23F))
    public static let lime = Self(background: Color(hex: 0xC6F432), ink: Color(hex: 0x10140A), shape: Color(hex: 0x2BB673))
    public static let pink = Self(background: Color(hex: 0xFF4FA3), ink: .white, shape: Color(hex: 0x6A35E8))
    public static let yellow = Self(background: Color(hex: 0xFFD23F), ink: Color(hex: 0x1C1404), shape: Color(hex: 0xFF3030))
    public static let teal = Self(background: Color(hex: 0x0FA68C), ink: .white, shape: Color(hex: 0xC6F432))
    public static let night = Self(background: Color(hex: 0x111216), ink: .white, shape: Color(hex: 0xFF3030))
}

/// Vollflächiger Hintergrund mit langsam treibenden Formen.
public struct StoryBackdrop: View {
    let theme: StoryTheme
    let seed: Int
    let isActive: Bool

    /// - Parameter seed: verschiebt die Formen, damit aufeinanderfolgende Seiten verschieden aussehen.
    public init(theme: StoryTheme, seed: Int, isActive: Bool) {
        self.theme = theme
        self.seed = seed
        self.isActive = isActive
    }

    public var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                theme.background
                Circle()
                    .fill(theme.shape.opacity(0.55))
                    .frame(width: size.width * 0.95)
                    .blur(radius: 60)
                    .offset(x: offset(size.width, 0.45), y: -size.height * (isActive ? 0.32 : 0.42))
                Circle()
                    .stroke(theme.ink.opacity(0.14), lineWidth: 2)
                    .frame(width: size.width * 1.4)
                    .scaleEffect(x: 1, y: 0.34)
                    .rotationEffect(.degrees(Double(seed * 23 % 50) - 25 + (isActive ? 8 : 0)))
                    .offset(y: size.height * 0.22)
                RoundedRectangle(cornerRadius: 48, style: .continuous)
                    .fill(theme.ink.opacity(0.06))
                    .frame(width: size.width * 0.8, height: size.width * 0.8)
                    .rotationEffect(.degrees(isActive ? 38 : 18))
                    .offset(x: offset(size.width, -0.55), y: size.height * 0.36)
            }
            .animation(.easeInOut(duration: 2.4), value: isActive)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func offset(_ width: CGFloat, _ factor: CGFloat) -> CGFloat {
        (seed.isMultiple(of: 2) ? 1 : -1) * width * factor
    }
}

/// Inhalte erscheinen nacheinander, sobald die Seite im Bild ist.
private struct StoryReveal: ViewModifier {
    let isActive: Bool
    let delay: Double

    func body(content: Content) -> some View {
        content
            .opacity(isActive ? 1 : 0)
            .offset(y: isActive ? 0 : 32)
            .blur(radius: isActive ? 0 : 8)
            .animation(isActive ? .spring(duration: 0.75, bounce: 0.28).delay(delay) : .linear(duration: 0.01), value: isActive)
    }
}

public extension View {
    func storyReveal(_ isActive: Bool, delay: Double = 0) -> some View {
        modifier(StoryReveal(isActive: isActive, delay: delay))
    }
}

/// Große Zahl, die beim Öffnen der Seite von 0 hochzählt.
public struct StoryNumber: View {
    let value: Double
    let fractionDigits: Int
    let isActive: Bool
    let delay: Double
    @State private var shown = 0.0

    public init(value: Double, fractionDigits: Int = 0, isActive: Bool, delay: Double = 0.25) {
        self.value = value
        self.fractionDigits = fractionDigits
        self.isActive = isActive
        self.delay = delay
    }

    public var body: some View {
        Text(GravityFormat.number(shown, maxFractionDigits: fractionDigits))
            .contentTransition(.numericText(value: shown))
            .monospacedDigit()
            .onAppear { update(isActive) }
            .onChange(of: isActive) { _, active in update(active) }
            .accessibilityLabel(GravityFormat.number(value, maxFractionDigits: fractionDigits))
    }

    private func update(_ active: Bool) {
        if active {
            withAnimation(.smooth(duration: 1.3).delay(delay)) { shown = value }
        } else {
            shown = 0
        }
    }
}

/// Typografie der Story-Seiten: plakativ, schwer, eng.
public enum StoryFont {
    // Sora fett wie der Rest der App (Runde 5, Wahl 9B vom 13.12.2026). Sora läuft breiter als die
    // schmalen Systemschnitte von vorher, daher etwas kleinere Größen.
    public static let eyebrow = Font.gravity(size: 15, weight: .bold)
    public static let giant = Font.gravity(size: 104, weight: .bold)
    public static let huge = Font.gravity(size: 64, weight: .bold)
    public static let title = Font.gravity(size: 36, weight: .bold)
    public static let statement = Font.gravity(size: 24, weight: .bold)
    public static let body = Font.gravity(size: 17, weight: .semibold)
}

/// Kleine Überschrift über der großen Zahl.
public struct StoryEyebrow: View {
    let text: String
    let isActive: Bool

    public init(text: String, isActive: Bool) {
        self.text = text
        self.isActive = isActive
    }

    public var body: some View {
        Text(text.uppercased())
            .font(StoryFont.eyebrow)
            .tracking(1.2)
            .opacity(0.8)
            .storyReveal(isActive)
    }
}

/// Zeile mit Kennzahl, z. B. „Ø pro Training · 1 h 05 min“.
public struct StoryFactRow: View {
    let title: String
    let value: String
    let detail: String?
    let theme: StoryTheme

    public init(title: String, value: String, detail: String? = nil, theme: StoryTheme) {
        self.title = title
        self.value = value
        self.detail = detail
        self.theme = theme
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(StoryFont.body)
                .opacity(0.75)
            Spacer(minLength: GravitySpacing.small)
            VStack(alignment: .trailing, spacing: 2) {
                Text(value).font(.gravity(.title3, weight: .heavy))
                if let detail {
                    Text(detail).font(.gravity(.footnote, weight: .semibold)).opacity(0.7)
                }
            }
            .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, GravitySpacing.small)
        .overlay(alignment: .bottom) {
            Rectangle().fill(theme.ink.opacity(0.18)).frame(height: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Säulen, die beim Öffnen der Seite nacheinander hochwachsen (Monate, Wochentage).
public struct StoryColumns: View {
    let values: [Int]
    let labels: [String]
    let highlight: Int?
    let theme: StoryTheme
    let isActive: Bool
    let height: CGFloat

    public init(values: [Int], labels: [String], highlight: Int?, theme: StoryTheme, isActive: Bool, height: CGFloat = 140) {
        self.values = values
        self.labels = labels
        self.highlight = highlight
        self.theme = theme
        self.isActive = isActive
        self.height = height
    }

    public var body: some View {
        let maximum = max(values.max() ?? 0, 1)
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(values.indices, id: \.self) { index in
                VStack(spacing: 6) {
                    if index == highlight {
                        Text("\(values[index])")
                            .font(.gravity(.caption, weight: .heavy))
                            .opacity(isActive ? 1 : 0)
                            .animation(.easeOut.delay(1.2), value: isActive)
                    }
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(theme.ink.opacity(index == highlight ? 1 : 0.32))
                        .frame(height: max(height * CGFloat(values[index]) / CGFloat(maximum) * (isActive ? 1 : 0), 4))
                        .animation(.spring(duration: 0.8, bounce: 0.3).delay(0.4 + Double(index) * 0.05), value: isActive)
                    Text(labels.indices.contains(index) ? labels[index] : "")
                        .font(.gravity(.caption2, weight: .bold))
                        .opacity(0.7)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: height + 40, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

/// Waagerechter Balken mit Anteil, für Muskel-Rankings.
public struct StoryShareBar: View {
    let title: String
    let share: Double
    let relative: Double
    let theme: StoryTheme
    let isActive: Bool
    let delay: Double

    /// - Parameters:
    ///   - share: angezeigter Anteil (0…1).
    ///   - relative: Balkenlänge im Verhältnis zum größten Eintrag (0…1).
    public init(title: String, share: Double, relative: Double, theme: StoryTheme, isActive: Bool, delay: Double) {
        self.title = title
        self.share = share
        self.relative = relative
        self.theme = theme
        self.isActive = isActive
        self.delay = delay
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(StoryFont.body)
                Spacer()
                Text(share.formatted(.percent.precision(.fractionLength(0)).locale(GravityFormat.locale)))
                    .font(.gravity(.subheadline, weight: .heavy))
                    .monospacedDigit()
            }
            GeometryReader { proxy in
                Capsule()
                    .fill(theme.ink.opacity(0.18))
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(theme.ink)
                            .frame(width: max(proxy.size.width * relative * (isActive ? 1 : 0), 10))
                            .animation(.spring(duration: 0.9, bounce: 0.2).delay(delay), value: isActive)
                    }
            }
            .frame(height: 12)
        }
        .accessibilityElement(children: .combine)
    }
}
