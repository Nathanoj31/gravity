import SwiftUI

/// Große Zahl mit Einheit im Kopfbereich einer Übersicht, z. B. „12 von 40 Stufen“ oder „86 Übungen“.
/// Darunter optional eine Zeile: hervorgehoben (mit Symbol, z. B. ein neuer Erfolg) oder als leiser Hinweis.
public struct HeroCount: View {
    private let value: String
    private let unit: String
    private let caption: String?
    private let captionImage: String?

    /// - Parameters:
    ///   - value: Die große Zahl, bereits formatiert.
    ///   - unit: Text hinter der Zahl, z. B. „von 40 Stufen“.
    ///   - caption: Zeile darunter.
    ///   - captionImage: Mit Symbol wird die Zeile in `GravityColor.highlight` hervorgehoben, ohne bleibt sie grau.
    public init(_ value: String, unit: String, caption: String? = nil, captionImage: String? = nil) {
        self.value = value
        self.unit = unit
        self.caption = caption
        self.captionImage = captionImage
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xxSmall) {
                CountUpText(value)
                    .font(GravityFont.heroValue)
                    .foregroundStyle(GravityColor.textPrimary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(unit)
                    .font(GravityFont.heroUnit)
                    .foregroundStyle(GravityColor.textSecondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            if let caption {
                if let captionImage {
                    Label(caption, systemImage: captionImage)
                        .font(.gravity(.subheadline, weight: .semibold))
                        .foregroundStyle(GravityColor.highlight)
                } else {
                    Text(caption)
                        .font(.gravity(.subheadline))
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
