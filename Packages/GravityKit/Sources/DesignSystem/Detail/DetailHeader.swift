import SwiftUI

/// Kopf einer Detailansicht: optional ein Titel, darunter der große Wert mit Einheit,
/// eine Zeile Kontext (Datum oder Zeitraum) und rechts eine farbige Einordnung wie „Gut“.
public struct DetailHeader: View {
    private let title: String?
    private let value: String
    private let unit: String?
    private let caption: String?
    private let rating: String?
    private let ratingColor: Color

    public init(
        title: String? = nil,
        value: String,
        unit: String? = nil,
        caption: String? = nil,
        rating: String? = nil,
        ratingColor: Color = GravityColor.accent
    ) {
        self.title = title
        self.value = value
        self.unit = unit
        self.caption = caption
        self.rating = rating
        self.ratingColor = ratingColor
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            if let title {
                Text(title)
                    .font(.title2.bold())
                    .foregroundStyle(GravityColor.textPrimary)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value)
                    .font(GravityFont.heroValue)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                if let unit {
                    Text(unit)
                        .font(GravityFont.heroUnit)
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
            .foregroundStyle(GravityColor.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)

            if caption != nil || rating != nil {
                HStack(alignment: .firstTextBaseline) {
                    if let caption {
                        Text(caption)
                            .font(.headline)
                            .foregroundStyle(GravityColor.textSecondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: GravitySpacing.xSmall)
                    if let rating {
                        Text(rating)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(ratingColor)
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
