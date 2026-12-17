import Analytics
import DesignSystem
import InsightsEngine
import StrengthEngine
import SwiftUI

/// Kraft-Level auf der Übungsseite (AN-19, Jonathans Wahl 9A am 13.12.2026): Stufe groß, darunter die Skala
/// von Einsteiger bis Elite mit Markierung und was bis zur nächsten Stufe fehlt.
struct StrengthLevelPanel: View {
    let report: RelativeStrength

    var body: some View {
        if let rating = report.rating {
            GravityPanel("Kraft-Level", footer: footer) {
                VStack(alignment: .leading, spacing: GravitySpacing.small) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(rating.level.displayName)
                            .font(.gravity(.title, weight: .bold))
                            .foregroundStyle(StrengthLevelStyle.color(rating.level))
                        Spacer()
                        Text("\(GravityFormat.number(rating.ratio, maxFractionDigits: 2)) × KG")
                            .font(.gravity(.subheadline, weight: .semibold))
                            .monospacedDigit()
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .outlineBackground(.capsule)
                    }
                    StrengthLevelScale(position: rating.position)
                    Text(nextText(rating))
                        .font(.gravity(.subheadline))
                        .foregroundStyle(GravityColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func nextText(_ rating: StrengthRating) -> String {
        guard let next = rating.nextLevel, let missing = rating.toNextLevel else {
            return String(localized: "Höchste Stufe erreicht.")
        }
        // Körpergewichtsübungen: in Wiederholungen statt kg, weil sie meist ohne Zusatz trainiert werden.
        if let reps = report.repsForNextLevel {
            let name = next.displayName
            let amount = Self.amount(missing)
            if let best = report.bestBodyweightReps, best > 0 {
                return String(localized: "\(reps) saubere Wdh. ohne Zusatz bis „\(name)“ (dein Bestwert: \(best)) – oder +\(amount) beim 1RM.")
            }
            return String(localized: "\(reps) saubere Wdh. ohne Zusatz bis „\(name)“ – oder +\(amount) beim geschätzten 1RM.")
        }
        return String(localized: "Noch +\(Self.amount(missing)) beim geschätzten 1RM bis „\(next.displayName)“.")
    }

    private static func amount(_ missing: Double) -> String {
        GravityFormat.weight(max(missing, 0.5).rounded(.up))
    }

    private var footer: String {
        var text = report.repsForNextLevel != nil || report.bestBodyweightReps != nil
            ? String(localized: "Gesamtlast (Körpergewicht + Zusatz) und Wiederholungen der letzten 90 Tage, als 1RM pro kg Körpergewicht")
            : String(localized: "Bestes geschätztes 1RM der letzten 90 Tage pro kg Körpergewicht")
        if let weight = report.currentBodyWeight {
            text += String(localized: " (\(GravityFormat.weight(weight)))")
        }
        return text + String(localized: ". Grobe Richtwerte aus gängigen Kraftstandards für Männer.")
    }
}

/// Fünf Abschnitte von Einsteiger bis Elite mit weißer Markierung.
struct StrengthLevelScale: View {
    /// 0…5
    let position: Double

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .leading) {
                    HStack(spacing: 4) {
                        ForEach(StrengthLevel.allCases, id: \.self) { level in
                            Capsule()
                                .fill(level.rawValue < Int(position) ? StrengthLevelStyle.color(level) : GravityColor.surfaceElevated)
                        }
                    }
                    .frame(height: 10)
                    Capsule()
                        .fill(.white)
                        .stroke(GravityColor.background, lineWidth: 3)
                        .frame(width: 16, height: 22)
                        .offset(x: min(max(position / 5 * width - 8, 0), width - 16))
                }
                .frame(height: 22)
            }
            .frame(height: 22)
            HStack {
                ForEach(StrengthLevel.allCases, id: \.self) { level in
                    Text(level.shortName)
                        .font(.gravity(.caption2))
                        .foregroundStyle(GravityColor.textTertiary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

enum StrengthLevelStyle {
    static func color(_ level: StrengthLevel) -> Color {
        switch level {
        case .newcomer: GravityColor.textTertiary
        case .beginner: GravityColor.textSecondary
        case .intermediate: GravityColor.Data.body
        case .strong: GravityColor.Data.strength
        case .elite: Color(hex: 0xF2C14E)
        }
    }
}

/// Relative Kraft (AN-21, Wahl 10A): Vielfaches des Körpergewichts mit Veränderung und Verlauf.
struct RelativeStrengthPanel: View {
    let report: RelativeStrength

    var body: some View {
        if let latest = report.latest {
            GravityPanel("Relative Kraft", footer: footer) {
                VStack(alignment: .leading, spacing: GravitySpacing.small) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(GravityFormat.number(latest, maxFractionDigits: 2))
                            .font(.gravity(size: 40, weight: .bold))
                            .monospacedDigit()
                        Text("× Körpergewicht")
                            .font(.gravity(.title3))
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                    if let change = report.change, let first = report.series.first {
                        RelativeChangeLine(change: change, since: first.date)
                    }
                    if report.series.count >= 2 {
                        MiniLineChart(values: report.series.suffix(24).map(\.value), color: GravityColor.Status.success)
                            .frame(height: 110)
                    }
                }
            }
        }
    }
}

extension RelativeStrengthPanel {
    private var footer: String {
        String(localized: "Geschätztes 1RM (bei Körpergewichtsübungen die Gesamtlast) pro kg Körpergewicht am Trainingstag.")
    }
}

/// „▲ 0,27 seit 12. Sep.“ als Kapsel und Text.
struct RelativeChangeLine: View {
    let change: Double
    let since: Date

    var body: some View {
        HStack(spacing: GravitySpacing.xSmall) {
            Text("\(change >= 0 ? "▲" : "▼") \(GravityFormat.number(abs(change), maxFractionDigits: 2))")
                .font(.gravity(.subheadline, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(change >= 0 ? GravityColor.Status.success : GravityColor.Status.warning)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .outlineBackground(.capsule)
            Text("seit \(GravityFormat.day(since))")
                .font(.gravity(.subheadline))
                .foregroundStyle(GravityColor.textSecondary)
        }
    }
}
