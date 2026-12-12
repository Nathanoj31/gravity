import SwiftUI

/// Veränderung einer Kennzahl gegenüber dem Vergleichszeitraum, z. B. `+12 %` in Grün.
public struct MetricTrend: Hashable, Sendable {
    public enum Direction: Hashable, Sendable {
        case increase
        case decrease
        case unchanged
    }

    /// Angezeigter Text, z. B. `+12 %` oder `+2,5 kg`.
    public let text: String
    public let direction: Direction
    /// `true` = besser, `false` = schlechter, `nil` = neutral (z. B. Körpergewicht ohne Ziel).
    public let isImprovement: Bool?

    public init(text: String, direction: Direction, isImprovement: Bool?) {
        self.text = text
        self.direction = direction
        self.isImprovement = isImprovement
    }

    /// Vergleicht zwei Werte.
    /// - Parameters:
    ///   - higherIsBetter: `nil`, wenn eine Richtung weder gut noch schlecht ist.
    ///   - formatDifference: Formatiert die absolute Differenz ohne Vorzeichen; ohne Angabe wird die Veränderung in Prozent gezeigt.
    /// - Returns: `nil`, wenn ein Prozentvergleich mit 0 als Ausgangswert nötig wäre.
    public init?(
        current: Double,
        previous: Double,
        higherIsBetter: Bool? = true,
        formatDifference: ((Double) -> String)? = nil
    ) {
        let difference = current - previous
        let direction: Direction = abs(difference) < 1e-9 ? .unchanged : (difference > 0 ? .increase : .decrease)
        let text: String
        if let formatDifference {
            let sign = switch direction {
            case .increase: "+"
            case .decrease: "−"
            case .unchanged: "±"
            }
            text = sign + formatDifference(abs(difference))
        } else {
            guard let percent = GravityFormat.percentChange(from: previous, to: current) else { return nil }
            text = percent
        }
        let isImprovement: Bool? = switch (direction, higherIsBetter) {
        case (.unchanged, _), (_, nil): nil
        case (.increase, let better?): better
        case (.decrease, let better?): !better
        }
        self.init(text: text, direction: direction, isImprovement: isImprovement)
    }

    public var color: Color {
        switch isImprovement {
        case true?: GravityColor.positive
        case false?: GravityColor.negative
        case nil: GravityColor.textSecondary
        }
    }

    public var systemImage: String {
        switch direction {
        case .increase: "arrow.up.circle.fill"
        case .decrease: "arrow.down.circle.fill"
        case .unchanged: "equal.circle.fill"
        }
    }
}

/// Kleines Abzeichen mit Pfeil und Veränderung, z. B. unter einer Kennzahl.
public struct TrendBadge: View {
    private let trend: MetricTrend

    public init(_ trend: MetricTrend) {
        self.trend = trend
    }

    public var body: some View {
        Label {
            Text(trend.text).monospacedDigit()
        } icon: {
            Image(systemName: trend.systemImage)
        }
        .labelStyle(.titleAndIcon)
        .font(.gravity(.subheadline, weight: .semibold))
        .foregroundStyle(trend.color)
        .lineLimit(1)
    }
}
