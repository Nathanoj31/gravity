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
    @State private var weekOffset = 0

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
        let analytics = WorkoutAnalytics(workouts: workouts)
        let date = analytics.calendar.date(byAdding: .weekOfYear, value: weekOffset, to: .now) ?? .now
        let week = analytics.week(containing: date)
        let weekWorkouts = analytics.workouts.filter { week.contains($0.startedAt) }
        let load = MuscleStatus.load(from: weekWorkouts)
        let maximum = max(load.values.map(\.sets).max() ?? 0, 1)
        GravityScreen("Volumen pro Muskel") {
            HStack {
                Button("Vorherige Woche", systemImage: "chevron.left") { weekOffset -= 1 }
                    .labelStyle(.iconOnly)
                Spacer()
                Text("KW \(analytics.calendar.component(.weekOfYear, from: week.start))")
                    .font(.headline)
                Spacer()
                Button("Nächste Woche", systemImage: "chevron.right") { weekOffset += 1 }
                    .labelStyle(.iconOnly)
                    .disabled(weekOffset >= 0)
            }
            .font(.title3)

            VStack(alignment: .leading, spacing: GravitySpacing.small) {
                SectionHeader("Balance")
                ForEach(Self.balances, id: \.title) { balance in
                    balanceRow(balance, ratio: MuscleBalance.ratio(load, balance.lhs, versus: balance.rhs))
                }
            }

            VStack(alignment: .leading, spacing: GravitySpacing.small) {
                SectionHeader("Sätze und Volumen")
                VStack(spacing: GravitySpacing.small) {
                    ForEach(MuscleGroup.allCases.sorted { (load[$0]?.sets ?? 0) > (load[$1]?.sets ?? 0) }, id: \.self) { muscle in
                        let value = load[muscle] ?? MuscleLoad()
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(muscle.displayName).font(.subheadline.weight(.semibold))
                                Spacer()
                                Text("\(GravityFormat.number(value.sets, maxFractionDigits: 1)) Sätze · \(GravityFormat.volume(value.volume))")
                                    .font(.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(GravityColor.textSecondary)
                            }
                            MiniProgressBar(fraction: value.sets / maximum, color: GravityColor.strength)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(GravitySpacing.medium)
                .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
                Text("Primäre Muskeln zählen voll, sekundäre halb.")
                    .font(.caption)
                    .foregroundStyle(GravityColor.textTertiary)
            }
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
                    Capsule().fill(GravityColor.strength).frame(width: proxy.size.width * (ratio ?? 0.5))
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
        .padding(GravitySpacing.medium)
        .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
    }
}

/// Zwei Muskelgruppen-Mengen für die Balance-Anzeige.
private struct BalancePair {
    let title: String
    let first: String
    let second: String
    let lhs: Set<MuscleGroup>
    let rhs: Set<MuscleGroup>
}
