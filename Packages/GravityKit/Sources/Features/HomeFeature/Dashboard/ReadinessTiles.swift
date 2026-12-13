import Analytics
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import Persistence
import StrengthEngine
import SwiftUI

/// Relative Kraft (AN-21, Wahl 10A): Vielfaches des Körpergewichts bei der häufigsten Grund- oder
/// Körpergewichtsübung der letzten 8 Wochen, mit Verlauf.
struct RelativeStrengthTile: DashboardTile {
    let id = "relativeStrength"
    let title = "Relative Kraft"
    let section = DashboardSection.strength
    let summary = "Geschätztes 1RM (bei Klimmzügen, Dips usw. die Gesamtlast) geteilt durch dein Körpergewicht, "
        + "für deine häufigste Grund- oder Körpergewichtsübung der letzten 8 Wochen."

    private func topExercise(_ data: DashboardData) -> Exercise? {
        let start = data.now.addingTimeInterval(-56 * 86_400)
        let bodyweightKinds: Set<ExerciseKind> = [.weightedBodyweight, .assistedBodyweight, .bodyweight]
        let counts = data.analytics.workouts
            .filter { $0.startedAt >= start }
            .flatMap(\.orderedExercises)
            .filter { !$0.loggedSets.isEmpty }
            .compactMap(\.exercise)
            .filter { StrengthLift.matching(name: $0.name) != nil || bodyweightKinds.contains($0.kind) }
            .reduce(into: [UUID: (Exercise, Int)]()) { result, exercise in
                result[exercise.id] = (exercise, (result[exercise.id]?.1 ?? 0) + 1)
            }
        return counts.values.max { $0.1 == $1.1 ? $0.0.name > $1.0.name : $0.1 < $1.1 }?.0
    }

    func destination(_ data: DashboardData) -> DashboardDestination? {
        topExercise(data).map { .action(.openExercise($0.id)) }
    }

    func makeView(_ data: DashboardData) -> AnyView {
        guard let exercise = topExercise(data) else {
            return AnyView(GravityTile(title: title, value: "–", subtitle: "Noch keine Grundübung", accent: GravityColor.Status.success))
        }
        let report = ExerciseHistory(exercise: exercise).relativeStrength(exerciseName: exercise.name, bodyWeights: data.bodyWeights, now: data.now)
        let values = report.series.map(\.value)
        return AnyView(GravityTile(
            title: title,
            value: report.latest.map { "\(GravityFormat.number($0, maxFractionDigits: 2)) × KG" } ?? "–",
            subtitle: exercise.name,
            accent: GravityColor.Status.success
        ) {
            if values.count < 2 {
                TileChartHint("Verlauf ab dem 2. Training")
            } else {
                MiniLineChart(values: Array(values.suffix(12)), color: GravityColor.Status.success)
            }
        })
    }
}

/// Bereitschaft (AN-20, Wahl 11A): Ring mit Tageswert und den drei Gründen daneben.
struct ReadinessTile: DashboardTile {
    let id = "readiness"
    let title = "Bereitschaft"
    let section = DashboardSection.readiness
    let summary = "Tageswert aus Schlaf der letzten Nacht (30 %), HRV der Apple Watch (30 %) und Ruhepuls (20 %), "
        + "beide gegen deinen 28-Tage-Schnitt, und Arbeitssätzen der letzten 7 Tage gegen deinen Wochenschnitt (20 %). "
        + "Richtwert, keine medizinische Aussage."
    let isWide = true

    func makeView(_ data: DashboardData) -> AnyView {
        guard let fitness = data.fitness else {
            return FitnessTileSupport.placeholder(title: title, accent: GravityColor.Status.success)
        }
        guard let readiness = Readiness(
            sleep: fitness.sleep,
            restingHeartRate: fitness.restingHeartRate,
            heartRateVariability: fitness.heartRateVariability,
            trainings: data.analytics.digests,
            now: data.now,
            calendar: data.analytics.calendar
        ) else {
            return AnyView(GravityTile(
                title: title,
                value: "–",
                subtitle: "Braucht Schlaf, HRV oder Ruhepuls aus Health",
                accent: GravityColor.Status.success,
                showsDisclosure: false
            ))
        }
        return AnyView(ReadinessTileView(readiness: readiness))
    }
}

struct ReadinessTileView: View {
    let readiness: Readiness

    var body: some View {
        HStack(spacing: GravitySpacing.medium) {
            ReadinessRing(score: readiness.score, color: ReadinessText.color(readiness.rating))
                .frame(width: 104, height: 104)
            VStack(alignment: .leading, spacing: 6) {
                Text(ReadinessText.headline(readiness.rating))
                    .font(.gravity(.headline))
                    .foregroundStyle(GravityColor.textPrimary)
                ForEach(readiness.parts, id: \.factor) { part in
                    HStack {
                        Text(ReadinessText.name(part.factor))
                            .foregroundStyle(GravityColor.textSecondary)
                        Spacer(minLength: GravitySpacing.xSmall)
                        Text(ReadinessText.value(part))
                            .fontWeight(.semibold)
                            .monospacedDigit()
                            .foregroundStyle(ReadinessText.color(part.rating))
                    }
                    .font(.gravity(.subheadline))
                }
            }
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelSurface()
        .accessibilityElement(children: .combine)
    }
}

/// Ring mit Prozentwert in der Mitte.
struct ReadinessRing: View {
    let score: Int
    let color: Color

    var body: some View {
        ZStack {
            Circle().stroke(GravityColor.surfaceElevated, lineWidth: 11)
            Circle()
                .trim(from: 0, to: Double(score) / 100)
                .stroke(color, style: StrokeStyle(lineWidth: 11, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(score) %")
                    .font(.gravity(.title2, weight: .bold))
                    .monospacedDigit()
                Text("bereit")
                    .font(.gravity(.caption))
                    .foregroundStyle(GravityColor.textSecondary)
            }
        }
        .padding(6)
    }
}

enum ReadinessText {
    static func headline(_ rating: Readiness.Rating) -> String {
        switch rating {
        case .good: "Gut für schwere Sätze"
        case .normal: "Normal trainieren"
        case .low: "Heute eher leicht"
        }
    }

    static func name(_ factor: Readiness.Factor) -> String {
        switch factor {
        case .sleep: "Schlaf"
        case .heartRateVariability: "HRV"
        case .restingHeartRate: "Ruhepuls"
        case .load: "Last 7 Tage"
        }
    }

    static func value(_ part: Readiness.Part) -> String {
        switch part.factor {
        case .sleep:
            return GravityFormat.hours(part.value)
        case .heartRateVariability:
            let percent = Int(((part.change ?? 0) * 100).rounded())
            let sign = percent > 0 ? "+" : percent < 0 ? "−" : "±"
            return "\(Int(part.value.rounded())) ms (\(sign)\(abs(percent)) %)"
        case .restingHeartRate:
            let change = Int((part.change ?? 0).rounded())
            let sign = change > 0 ? "+" : change < 0 ? "−" : "±"
            return "\(Int(part.value.rounded())) (\(sign)\(abs(change)))"
        case .load:
            return part.value > 1.3 ? "hoch" : part.value < 0.7 ? "niedrig" : "normal"
        }
    }

    static func color(_ rating: Readiness.Rating) -> Color {
        switch rating {
        case .good: GravityColor.Status.success
        case .normal: GravityColor.textPrimary
        case .low: GravityColor.Status.warning
        }
    }
}
