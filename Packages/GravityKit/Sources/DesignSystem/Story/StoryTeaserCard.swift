import SwiftUI

/// Farbige Vorschaukarte als Einstieg in eine Story (Gravity Wrapped, Wochen-Rückblick):
/// Verlauf in den Story-Farben mit einer Form oben rechts, kleine Überschrift, großer Titel,
/// eine Zeile Zahlen und ein weißer „Ansehen“-Knopf. Optional ein X zum Ausblenden.
public struct StoryTeaserCard: View {
    private let eyebrow: String
    private let title: String
    private let summary: String
    private let colors: [Color]
    private let shape: Color
    private let onOpen: () -> Void
    private let onDismiss: (() -> Void)?

    /// - Parameters:
    ///   - eyebrow: Kleine Überschrift in Großbuchstaben, z. B. „Gravity Wrapped“.
    ///   - title: Großer Titel, z. B. „2026“ oder „KW 49“.
    ///   - summary: Zahlen in einer Zeile, z. B. „148 Trainings · 612 t · 38 Rekorde“.
    ///   - colors: Verlauf von oben links nach unten rechts.
    ///   - shape: Farbe des Kreises oben rechts.
    public init(
        eyebrow: String,
        title: String,
        summary: String,
        colors: [Color] = [StoryTheme.red.background, StoryTheme.violet.background],
        shape: Color = StoryTheme.yellow.background,
        onOpen: @escaping () -> Void,
        onDismiss: (() -> Void)? = nil
    ) {
        self.eyebrow = eyebrow
        self.title = title
        self.summary = summary
        self.colors = colors
        self.shape = shape
        self.onOpen = onOpen
        self.onDismiss = onDismiss
    }

    public var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
                Text(eyebrow.uppercased())
                    .font(.gravity(.caption, weight: .heavy))
                    .tracking(1.5)
                Text(title)
                    .font(.gravity(size: 46, weight: .black))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: GravitySpacing.xSmall)
                HStack(alignment: .bottom) {
                    Text(summary)
                        .font(.gravity(.subheadline, weight: .semibold))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: GravitySpacing.small)
                    Text("Ansehen")
                        .font(.gravity(.subheadline, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, GravitySpacing.medium)
                        .padding(.vertical, 7)
                        .background(.white, in: .capsule)
                }
            }
            .foregroundStyle(.white)
            .padding(GravitySpacing.medium)
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
            .background {
                ZStack(alignment: .topTrailing) {
                    LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    Circle()
                        .fill(shape.opacity(0.85))
                        .frame(width: 120, height: 120)
                        .offset(x: 34, y: -40)
                }
            }
            .clipShape(.rect(cornerRadius: GravityRadius.tile, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            if let onDismiss {
                Button("Ausblenden", systemImage: "xmark", action: onDismiss)
                    .labelStyle(.iconOnly)
                    .font(.gravity(.footnote, weight: .bold))
                    .foregroundStyle(.black.opacity(0.7))
                    .frame(width: 32, height: 32)
                    .contentShape(.rect)
                    .padding(GravitySpacing.xxSmall)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(eyebrow) \(title), \(summary)")
        .accessibilityHint("Öffnet die Story")
    }
}

#Preview {
    StoryTeaserCard(eyebrow: "Gravity Wrapped", title: "2026", summary: "148 Trainings · 612 t · 38 Rekorde") {}
        .padding()
        .background(GravityColor.background)
}
