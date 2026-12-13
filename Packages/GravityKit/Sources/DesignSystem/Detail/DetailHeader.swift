import SwiftUI

/// Kopf einer Detailansicht: optional ein Titel, darunter der große Wert mit Einheit,
/// optional eine Pille mit der Veränderung („▲ 0,6 kg gegenüber vor 30 Tagen“),
/// eine Zeile Kontext (Datum oder Zeitraum) und rechts eine farbige Einordnung wie „Gut“.
public struct DetailHeader: View {
    private let title: String?
    private let value: String
    private let unit: String?
    private let caption: String?
    private let rating: String?
    private let ratingColor: Color
    private let change: MetricTrend?
    private let changeCaption: String?

    /// - Parameters:
    ///   - change: Veränderung zum Vergleichszeitraum, als Pille unter dem Wert.
    ///   - changeCaption: Text neben der Pille, z. B. „gegenüber vor 30 Tagen“.
    public init(
        title: String? = nil,
        value: String,
        unit: String? = nil,
        caption: String? = nil,
        rating: String? = nil,
        ratingColor: Color = GravityColor.accent,
        change: MetricTrend? = nil,
        changeCaption: String? = nil
    ) {
        self.title = title
        self.value = value
        self.unit = unit
        self.caption = caption
        self.rating = rating
        self.ratingColor = ratingColor
        self.change = change
        self.changeCaption = changeCaption
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            if let title {
                Text(title)
                    .font(.gravity(.title2, weight: .bold))
                    .foregroundStyle(GravityColor.textPrimary)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                CountUpText(value)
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

            if let change {
                HStack(spacing: GravitySpacing.xSmall) {
                    ChangePill(trend: change)
                    if let changeCaption {
                        Text(changeCaption)
                            .font(.gravity(.subheadline))
                            .foregroundStyle(GravityColor.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
                .padding(.bottom, GravitySpacing.xxSmall)
            }

            if caption != nil || rating != nil {
                HStack(alignment: .firstTextBaseline) {
                    if let caption {
                        Text(caption)
                            .font(.gravity(.headline))
                            .foregroundStyle(GravityColor.textSecondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: GravitySpacing.xSmall)
                    if let rating {
                        Text(rating)
                            .font(.gravity(.title3, weight: .semibold))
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

/// Veränderung als Kapsel mit kleinem Dreieck, z. B. „▲ 0,6 kg“ in Grün.
public struct ChangePill: View {
    private let trend: MetricTrend
    private let isCompact: Bool

    /// - Parameter isCompact: Kleinere Schrift für Kacheln.
    public init(trend: MetricTrend, isCompact: Bool = false) {
        self.trend = trend
        self.isCompact = isCompact
    }

    public var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.gravity(size: isCompact ? 7 : 9, weight: .bold))
            Text(trend.text.trimmingCharacters(in: CharacterSet(charactersIn: "+−-±")))
                .monospacedDigit()
        }
        .font(.gravity(isCompact ? .caption : .subheadline, weight: .semibold))
        .foregroundStyle(trend.color)
        .padding(.horizontal, isCompact ? GravitySpacing.xSmall : GravitySpacing.small)
        .padding(.vertical, isCompact ? 3 : 5)
        .outlineBackground(.capsule, color: trend.color.opacity(0.6), lineWidth: isCompact ? 1 : 1.5)
        .lineLimit(1)
        .fixedSize()
    }

    private var icon: String {
        switch trend.direction {
        case .increase: "arrowtriangle.up.fill"
        case .decrease: "arrowtriangle.down.fill"
        case .unchanged: "equal"
        }
    }
}
