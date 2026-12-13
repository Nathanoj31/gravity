import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

// Zusammenfassung als „Missionsbericht“ (Design-Runde 4, 12F): technisch wie ein Protokoll, Monospace für
// Zahlen und Beschriftungen, Kennzahlen im Raster mit Strich links, darunter jede Übung mit bestem Satz und
// Veränderung zum letzten Mal, die belasteten Muskeln und der Vergleich mit dem letzten Training desselben Tags.

/// Eine Kennzahl im Bericht, z. B. „DAUER 58:12“.
struct ReportStat: Identifiable {
    let label: String
    let value: String
    var color: Color = GravityColor.textPrimary

    var id: String { label }
}

/// Eine Übung im Bericht.
struct ReportExerciseLine: Identifiable {
    let id: UUID
    let name: String
    let sets: Int
    /// Bester Arbeitssatz, z. B. „82,5 kg × 8“.
    let best: String?
    /// Volumen dieser Übung im Vergleich zum letzten Training mit ihr (0,06 = +6 %).
    let change: Double?

    /// Übungen mit abgehakten Arbeitssätzen, in Trainingsreihenfolge.
    static func lines(for workout: Workout, earlier workouts: [Workout]) -> [ReportExerciseLine] {
        workout.orderedExercises.compactMap { entry in
            guard let exercise = entry.exercise else { return nil }
            let sets = entry.loggedSets.filter(\.countsTowardStatistics)
            guard !sets.isEmpty else { return nil }
            let best = sets.max { load($0) < load($1) }
            return ReportExerciseLine(
                id: entry.id,
                name: exercise.name,
                sets: sets.count,
                best: best.map { SetValuesFormat.describe($0.values, kind: exercise.kind, includesRIR: false) },
                change: change(of: exercise.id, volume: WorkoutTotals(sets: sets).volume, before: workout.startedAt, in: workouts)
            )
        }
    }

    /// Volumen eines Satzes; bei gleichem Volumen (z. B. Körpergewicht ohne Gewicht) zählen die Wdh.
    private static func load(_ set: LoggedSet) -> Double {
        let volume = WorkoutTotals(sets: [set]).volume
        return volume > 0 ? volume : Double(set.values.reps ?? 0)
    }

    private static func change(of exerciseID: UUID, volume: Double, before date: Date, in workouts: [Workout]) -> Double? {
        guard volume > 0 else { return nil }
        // `workouts` ist neueste zuerst sortiert (`GravityQueries.finishedWorkouts`).
        for workout in workouts where workout.startedAt < date {
            let entries = workout.orderedExercises.filter { $0.exercise?.id == exerciseID }
            guard !entries.isEmpty else { continue }
            let previous = WorkoutTotals(sets: entries.flatMap(\.loggedSets)).volume
            return previous > 0 ? volume / previous - 1 : nil
        }
        return nil
    }
}

/// Kopf des Berichts: „BERICHT · 13.12. · 19:04–20:02“, darunter der Name in Versalien mit grünem Haken.
struct ReportHeader: View {
    let summary: WorkoutSummary

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            Text(caption)
                .font(.gravity(.caption, weight: .semibold, design: .monospaced))
                .foregroundStyle(GravityColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xSmall) {
                Text(summary.title.uppercased())
                    .font(.gravity(size: 28, weight: .bold, design: .monospaced))
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                Image(systemName: "checkmark")
                    .font(.gravity(.title3, weight: .bold))
                    .foregroundStyle(GravityColor.Status.success)
                    .accessibilityHidden(true)
            }
            Text("Mission abgeschlossen · im Verlauf gesichert")
                .font(.gravity(.footnote, weight: .medium, design: .monospaced))
                .foregroundStyle(GravityColor.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, GravitySpacing.small)
        .accessibilityElement(children: .combine)
    }

    private var caption: String {
        let end = summary.startedAt.addingTimeInterval(summary.duration)
        return "BERICHT · \(GravityFormat.day(summary.startedAt).uppercased()) · "
            + "\(GravityFormat.time(summary.startedAt))–\(GravityFormat.time(end))"
    }
}

/// Kennzahlen zu zweit nebeneinander, jede mit feinem Strich links.
struct ReportStatGrid: View {
    let stats: [ReportStat]

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: GravitySpacing.small), GridItem(.flexible(), spacing: GravitySpacing.small)],
            alignment: .leading,
            spacing: GravitySpacing.small
        ) {
            ForEach(stats) { stat in
                VStack(alignment: .leading, spacing: 2) {
                    Text(stat.label)
                        .font(.gravity(.caption2, weight: .semibold, design: .monospaced))
                        .foregroundStyle(GravityColor.textTertiary)
                    Text(stat.value)
                        .font(.gravity(.title3, weight: .semibold, design: .monospaced))
                        .foregroundStyle(stat.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, GravitySpacing.xSmall)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(GravityColor.textPrimary.opacity(0.2))
                        .frame(width: 2)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// Protokoll je Übung: Name, Sätze und bester Satz, rechts die Veränderung zum letzten Mal.
struct ReportExerciseLog: View {
    let lines: [ReportExerciseLine]

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            SectionTitle("Protokoll")
            VStack(spacing: 0) {
                ForEach(Array(lines.enumerated()), id: \.element.id) { index, line in
                    row(index: index + 1, line: line)
                    if index < lines.count - 1 {
                        GravityColor.gridLine.frame(height: 1)
                    }
                }
            }
        }
    }

    private func row(index: Int, line: ReportExerciseLine) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.small) {
            Text(String(format: "%02d", index))
                .font(.gravity(.caption, weight: .semibold, design: .monospaced))
                .foregroundStyle(GravityColor.textTertiary)
            VStack(alignment: .leading, spacing: 2) {
                Text(line.name)
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(1)
                Text(detail(line))
                    .font(.gravity(.caption, design: .monospaced))
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: GravitySpacing.xSmall)
            if let change = line.change {
                Text(Self.percent(change))
                    .font(.gravity(.caption, weight: .bold, design: .monospaced))
                    .foregroundStyle(Self.color(change))
            } else {
                Text("NEU")
                    .font(.gravity(.caption2, weight: .bold, design: .monospaced))
                    .foregroundStyle(GravityColor.textTertiary)
            }
        }
        .padding(.vertical, GravitySpacing.xSmall)
        .accessibilityElement(children: .combine)
    }

    private func detail(_ line: ReportExerciseLine) -> String {
        let sets = GravityFormat.count(line.sets, "Satz", "Sätze")
        guard let best = line.best else { return sets }
        return "\(sets) · max \(best)"
    }

    /// „▲ 6 %“, „▼ 3 %“ oder „= 0 %“.
    static func percent(_ change: Double) -> String {
        let value = Int((change * 100).rounded())
        if value > 0 { return "▲ \(value) %" }
        if value < 0 { return "▼ \(-value) %" }
        return "= 0 %"
    }

    static func color(_ change: Double) -> Color {
        let value = Int((change * 100).rounded())
        if value > 0 { return GravityColor.Status.success }
        if value < 0 { return GravityColor.Status.warning }
        return GravityColor.textSecondary
    }
}

/// Belastete Muskeln mit Satzanzahl als feine Balken.
struct ReportMuscles: View {
    let setsPerMuscle: [MuscleGroup: Double]

    var body: some View {
        let top = setsPerMuscle.filter { $0.value > 0 }.sorted { $0.value > $1.value }.prefix(5)
        let maxSets = top.first?.value ?? 1
        if !top.isEmpty {
            VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                SectionTitle("Muskeln")
                ForEach(Array(top), id: \.key) { item in
                    let sets = item.value
                    HStack(spacing: GravitySpacing.small) {
                        Text(item.key.displayName)
                            .font(.gravity(.footnote, weight: .medium))
                            .foregroundStyle(GravityColor.textPrimary)
                            .frame(width: 110, alignment: .leading)
                            .lineLimit(1)
                        GeometryReader { proxy in
                            Capsule()
                                .fill(GravityColor.Data.strength)
                                .frame(width: max(proxy.size.width * sets / maxSets, 4), height: 4)
                                .frame(maxHeight: .infinity, alignment: .center)
                        }
                        .frame(height: 12)
                        Text(Self.sets(sets))
                            .font(.gravity(.caption, design: .monospaced))
                            .foregroundStyle(GravityColor.textSecondary)
                            .frame(width: 44, alignment: .trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    /// „4“ oder „2,5“ Sätze (Hilfsmuskeln zählen halb).
    private static func sets(_ value: Double) -> String {
        value.rounded() == value ? "\(Int(value))" : value.formatted(.number.precision(.fractionLength(1)).locale(GravityFormat.locale))
    }
}
