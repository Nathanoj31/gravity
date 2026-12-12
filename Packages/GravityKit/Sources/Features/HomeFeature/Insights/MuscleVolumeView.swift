import Analytics
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import Persistence
import StrengthEngine
import SwiftData
import SwiftUI

/// Volumen pro Muskelgruppe und Woche mit Muskel-Balance (AN-04).
struct MuscleVolumeView: View {
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @State private var range = TimeRangeSelection(range: .week)

    /// Paare für die Balance: Push/Pull und Ober-/Unterkörper.
    private static let balances: [BalancePair] = [
        BalancePair(
            title: "Push / Pull",
            first: "Push",
            second: "Pull",
            lhs: [.chest, .frontDelts, .sideDelts, .triceps],
            rhs: [.lats, .upperBack, .rearDelts, .biceps]
        ),
        BalancePair(
            title: "Oberkörper / Unterkörper",
            first: "Oben",
            second: "Unten",
            lhs: Set(MuscleGroup.allCases.filter { $0.region == .upperBody }),
            rhs: Set(MuscleGroup.allCases.filter { $0.region == .lowerBody })
        ),
    ]

    var body: some View {
        SkeletonGate(.detail, title: "Volumen pro Muskel") {
            page
        }
    }

    @ViewBuilder private var page: some View {
        let analytics = WorkoutAnalytics.cached(workouts)
        let interval = range.interval()
        let load = MuscleStatus.load(from: analytics.workouts.filter { interval.contains($0.startedAt) })
        let previousLoad = range.previousInterval().map { previous in
            MuscleStatus.load(from: analytics.workouts.filter { previous.contains($0.startedAt) })
        }
        let totalSets = load.values.reduce(0) { $0 + $1.sets }
        let totalVolume = load.values.reduce(0) { $0 + $1.volume }
        let rows = MuscleGroup.allCases
            .map { MuscleRow(muscle: $0, load: load[$0] ?? MuscleLoad(), previousSets: previousLoad?[$0]?.sets) }
            .filter { $0.load.sets > 0 || ($0.previousSets ?? 0) > 0 }
            .sorted { $0.load.sets > $1.load.sets }
        DetailScreen("Volumen pro Muskel") {
            DetailHeader(
                value: GravityFormat.number(totalSets, maxFractionDigits: 1),
                unit: String(localized: "Sätze"),
                caption: GravityFormat.dateRange(interval),
                rating: GravityFormat.volume(totalVolume),
                ratingColor: GravityColor.strength,
                change: previousLoad.flatMap { previous in
                    MetricTrend(current: totalSets, previous: previous.values.reduce(0) { $0 + $1.sets })
                },
                changeCaption: String(localized: "zum Zeitraum davor")
            )
            TimeRangeBar(selection: $range, ranges: [.week, .month, .quarter])
        } content: {
            GravityPanel("Balance") {
                ForEach(Self.balances, id: \.title) { balance in
                    balanceRow(balance, ratio: MuscleBalance.ratio(load, balance.lhs, versus: balance.rhs))
                }
            }
            if rows.isEmpty {
                PanelEmptyState(
                    "Keine Sätze",
                    message: "In diesem Zeitraum gibt es kein Krafttraining.",
                    systemImage: "figure.strengthtraining.traditional",
                    tint: GravityColor.strength
                )
            } else {
                if rows.count >= 3 {
                    GravityPanel("Verteilung", footer: "Die sechs meisttrainierten Muskeln. Grau: der Zeitraum davor.") {
                        MuscleRadar(rows: Array(rows.prefix(6)))
                            .frame(height: 240)
                            .padding(.vertical, GravitySpacing.xSmall)
                    }
                }
                GravityPanel("Sätze je Muskel", footer: "Primäre Muskeln zählen voll, sekundäre halb. Grauer Strich: der Zeitraum davor.") {
                    muscleBars(rows)
                }
            }
        }
    }

    /// Name und Wert über dem Balken statt Achsenbeschriftung im Diagramm, damit sich nichts überlappt.
    private func muscleBars(_ rows: [MuscleRow]) -> some View {
        let maximum = max(rows.map { max($0.load.sets, $0.previousSets ?? 0) }.max() ?? 1, 1)
        return LabeledBarList(rows: rows.map { row in
            LabeledBar(
                id: row.muscle.rawValue,
                label: row.muscle.displayName,
                value: GravityFormat.number(row.load.sets, maxFractionDigits: 1),
                fraction: row.load.sets / maximum,
                color: Self.color(for: row.muscle.region),
                comparisonFraction: row.previousSets.map { $0 / maximum }
            )
        })
        .padding(.vertical, GravitySpacing.xxSmall)
    }

    private static func color(for region: BodyRegion) -> Color {
        switch region {
        case .upperBody: GravityColor.strength
        case .core: GravityColor.highlight
        case .lowerBody: GravityColor.body
        }
    }

    /// Balance von der Mitte aus: weißer Strich = 50 : 50, der Balken wächst zur stärkeren Seite.
    /// Bis 15 Prozentpunkte Abweichung gilt als ausgeglichen (grün), darüber Amber.
    private func balanceRow(_ balance: BalancePair, ratio: Double?) -> some View {
        let offset = (ratio ?? 0.5) - 0.5
        let isBalanced = abs(offset) <= 0.15
        let color = isBalanced ? GravityColor.Status.success : GravityColor.Status.warning
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(balance.first)
                Spacer()
                Text(balance.second)
            }
            .font(.gravity(.subheadline, weight: .semibold))
            .foregroundStyle(GravityColor.textPrimary)
            GeometryReader { proxy in
                let half = proxy.size.width / 2
                ZStack(alignment: .leading) {
                    Capsule().fill(GravityColor.surfaceElevated)
                    Capsule()
                        .fill(color)
                        .frame(width: max(half * abs(offset) * 2, ratio == nil ? 0 : 4))
                        .offset(x: offset > 0 ? half - half * abs(offset) * 2 : half)
                    Rectangle()
                        .fill(GravityColor.textPrimary)
                        .frame(width: 2, height: 16)
                        .offset(x: half - 1)
                }
            }
            .frame(height: 10)
            Text(balanceText(balance, ratio: ratio))
                .font(.gravity(.caption))
                .foregroundStyle(ratio == nil ? GravityColor.textTertiary : (isBalanced ? GravityColor.textSecondary : color))
                .frame(maxWidth: .infinity)
        }
        .padding(.vertical, GravitySpacing.xxSmall)
        .accessibilityElement(children: .combine)
    }

    /// „ausgeglichen · 55 : 45“ oder „22 % mehr Push · 72 : 28“.
    private func balanceText(_ balance: BalancePair, ratio: Double?) -> String {
        guard let ratio else { return String(localized: "Keine Sätze") }
        let lhs = Int((ratio * 100).rounded())
        let split = "\(lhs) : \(100 - lhs)"
        guard abs(ratio - 0.5) > 0.15 else { return String(localized: "ausgeglichen · \(split)") }
        let stronger = ratio > 0.5 ? balance.first : balance.second
        return String(localized: "\(abs(lhs * 2 - 100)) % mehr \(stronger) · \(split)")
    }
}

/// Netz-Diagramm der meisttrainierten Muskeln: Fläche = dieser Zeitraum, graue Linie = der Zeitraum davor.
private struct MuscleRadar: View {
    let rows: [MuscleRow]

    var body: some View {
        let maximum = max(rows.map { max($0.load.sets, $0.previousSets ?? 0) }.max() ?? 1, 1)
        let current = rows.map { $0.load.sets / maximum }
        let previous = rows.map { ($0.previousSets ?? 0) / maximum }
        GeometryReader { proxy in
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            let radius = min(proxy.size.width, proxy.size.height) / 2 - 28
            ZStack {
                ForEach([1.0, 0.66, 0.33], id: \.self) { level in
                    polygon(Array(repeating: level, count: rows.count), center: center, radius: radius)
                        .stroke(GravityColor.surfaceElevated, lineWidth: 1)
                }
                if previous.contains(where: { $0 > 0 }) {
                    polygon(previous, center: center, radius: radius)
                        .stroke(GravityColor.textTertiary, lineWidth: 2)
                }
                polygon(current, center: center, radius: radius)
                    .fill(GravityColor.Data.strength.opacity(0.3))
                polygon(current, center: center, radius: radius)
                    .stroke(GravityColor.Data.strength, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    Text(row.muscle.displayName)
                        .font(.gravity(.caption2, weight: .medium))
                        .foregroundStyle(GravityColor.textSecondary)
                        .fixedSize()
                        .position(point(index, value: 1, center: center, radius: radius + 18))
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            rows.map { "\($0.muscle.displayName) \(GravityFormat.number($0.load.sets, maxFractionDigits: 1))" }.joined(separator: ", ")
        )
    }

    private func point(_ index: Int, value: Double, center: CGPoint, radius: CGFloat) -> CGPoint {
        let angle = Double(index) / Double(rows.count) * 2 * .pi - .pi / 2
        return CGPoint(x: center.x + cos(angle) * radius * value, y: center.y + sin(angle) * radius * value)
    }

    private func polygon(_ values: [Double], center: CGPoint, radius: CGFloat) -> Path {
        Path { path in
            for (index, value) in values.enumerated() {
                let point = point(index, value: value, center: center, radius: radius)
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.closeSubpath()
        }
    }
}

/// Eine Zeile im Muskel-Diagramm.
private struct MuscleRow: Identifiable {
    let muscle: MuscleGroup
    let load: MuscleLoad
    let previousSets: Double?

    var id: MuscleGroup { muscle }
}

/// Zwei Muskelgruppen-Mengen für die Balance-Anzeige.
private struct BalancePair {
    let title: String
    let first: String
    let second: String
    let lhs: Set<MuscleGroup>
    let rhs: Set<MuscleGroup>
}
