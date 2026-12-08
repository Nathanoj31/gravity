import Analytics
import Charts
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
                ratingColor: GravityColor.strength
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
                GravityPanel("Sätze je Muskel", footer: "Primäre Muskeln zählen voll, sekundäre halb. Grauer Strich: der Zeitraum davor.") {
                    muscleChart(rows)
                }
            }
        }
    }

    private func muscleChart(_ rows: [MuscleRow]) -> some View {
        Chart {
            ForEach(rows) { row in
                BarMark(x: .value("Sätze", row.load.sets), y: .value("Muskel", row.muscle.displayName), height: .ratio(0.55))
                    .foregroundStyle(Self.color(for: row.muscle.region).gradient)
                    .cornerRadius(4)
                    .annotation(position: .trailing, spacing: 6) {
                        Text(GravityFormat.number(row.load.sets, maxFractionDigits: 1))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                if let previous = row.previousSets {
                    PointMark(x: .value("Vorher", previous), y: .value("Muskel", row.muscle.displayName))
                        .symbol {
                            Capsule()
                                .fill(GravityColor.textTertiary)
                                .frame(width: 3, height: 16)
                        }
                }
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks { _ in
                AxisValueLabel().foregroundStyle(GravityColor.textPrimary)
            }
        }
        .chartXScale(range: .plotDimension(endPadding: 36))
        .frame(height: CGFloat(rows.count) * 30 + 8)
        .padding(.vertical, GravitySpacing.xxSmall)
    }

    private static func color(for region: BodyRegion) -> Color {
        switch region {
        case .upperBody: GravityColor.strength
        case .core: GravityColor.highlight
        case .lowerBody: GravityColor.body
        }
    }

    private func balanceRow(_ balance: BalancePair, ratio: Double?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(balance.title).font(.subheadline.weight(.semibold))
                Spacer()
                if let ratio {
                    Text("\(Int((ratio * 100).rounded())) : \(Int(((1 - ratio) * 100).rounded()))")
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.textSecondary)
                } else {
                    Text("Keine Sätze").font(.caption).foregroundStyle(GravityColor.textSecondary)
                }
            }
            GeometryReader { proxy in
                HStack(spacing: 2) {
                    Capsule().fill(GravityColor.strength).frame(width: max(proxy.size.width * (ratio ?? 0.5) - 1, 0))
                    Capsule().fill(GravityColor.body)
                }
            }
            .frame(height: 8)
            .opacity(ratio == nil ? 0.3 : 1)
            HStack {
                Text(balance.first)
                Spacer()
                Text(balance.second)
            }
            .font(.caption2)
            .foregroundStyle(GravityColor.textTertiary)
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
