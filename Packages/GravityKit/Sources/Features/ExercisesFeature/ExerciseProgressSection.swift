import Analytics
import Charts
import DesignSystem
import Domain
import InsightsEngine
import Persistence
import StrengthEngine
import SwiftUI

/// Verlauf, geschätztes 1RM, Bestleistungen und letzte Einheiten einer Übung (EX-09, AN-02, AN-03).
struct ExerciseProgressSection: View {
    let exercise: Exercise

    var body: some View {
        let history = ExerciseHistory(exercise: exercise)
        if history.sessions.isEmpty {
            Section("Verlauf") {
                Text("Noch keine abgeschlossene Einheit mit dieser Übung.")
                    .foregroundStyle(GravityColor.textSecondary)
            }
        } else {
            chartSection(history)
            recordsSection(history.records)
            recentSection(history)
        }
    }

    private var usesWeight: Bool {
        exercise.kind != .cardio && exercise.kind != .duration
    }

    @ViewBuilder
    private func chartSection(_ history: ExerciseHistory) -> some View {
        let oneRepMax = history.oneRepMaxSeries
        let showsOneRepMax = usesWeight && !oneRepMax.isEmpty
        let points = showsOneRepMax ? oneRepMax : history.volumeSeries
        Section {
            if let latest = points.last {
                LabeledContent(showsOneRepMax ? "Geschätztes 1RM" : "Volumen letzte Einheit") {
                    Text(GravityFormat.weight(latest.value.rounded()))
                        .font(.headline)
                        .monospacedDigit()
                }
            }
            Chart(Array(points.enumerated()), id: \.offset) { _, point in
                LineMark(x: .value("Datum", point.date), y: .value("Wert", point.value))
                    .foregroundStyle(GravityColor.strength)
                    .interpolationMethod(.catmullRom)
                PointMark(x: .value("Datum", point.date), y: .value("Wert", point.value))
                    .foregroundStyle(GravityColor.strength)
                    .symbolSize(24)
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .frame(height: 180)
            .accessibilityLabel(showsOneRepMax ? "Verlauf des geschätzten 1RM" : "Verlauf des Volumens")
        } header: {
            Text("Verlauf")
        } footer: {
            if showsOneRepMax {
                Text("1RM nach Epley aus Sätzen bis 12 Wiederholungen, umgerechnet auf die Referenz-Variante.")
            }
        }
    }

    private func recordsSection(_ records: PersonalRecords) -> some View {
        Section("Bestleistungen") {
            if let weight = records.heaviestWeight {
                LabeledContent(PersonalRecordKind.heaviestWeight.displayName, value: GravityFormat.weight(weight))
            }
            if let oneRepMax = records.bestOneRepMax {
                LabeledContent(PersonalRecordKind.bestOneRepMax.displayName, value: GravityFormat.weight(oneRepMax.rounded()))
            }
            if let setVolume = records.bestSetVolume {
                LabeledContent(PersonalRecordKind.bestSetVolume.displayName, value: GravityFormat.volume(setVolume))
            }
            if let sessionVolume = records.bestSessionVolume {
                LabeledContent(PersonalRecordKind.bestSessionVolume.displayName, value: GravityFormat.volume(sessionVolume))
            }
            let weights = records.mostRepsByWeight.keys.sorted(by: >).prefix(5).map { $0 }
            if !weights.isEmpty {
                DisclosureGroup(PersonalRecordKind.mostReps.displayName) {
                    ForEach(weights, id: \.self) { weight in
                        LabeledContent(GravityFormat.weight(weight), value: "\(records.mostRepsByWeight[weight] ?? 0) Wdh.")
                    }
                }
            }
        }
    }

    private func recentSection(_ history: ExerciseHistory) -> some View {
        Section("Letzte Einheiten") {
            ForEach(history.recentEntries()) { entry in
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.workout.map { GravityFormat.day($0.startedAt) } ?? "")
                        .font(.subheadline.weight(.semibold))
                    Text(summary(of: entry))
                        .font(.footnote)
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
        }
    }

    /// Arbeitssätze kompakt, z. B. „80 kg × 8 · 80 kg × 7“.
    private func summary(of entry: WorkoutExercise) -> String {
        entry.loggedSets
            .filter(\.countsTowardStatistics)
            .map { set in
                let reps = set.values.reps.map { " × \($0)" } ?? ""
                if let weight = set.values.weight { return GravityFormat.weight(weight) + reps }
                if let seconds = set.values.durationSeconds { return GravityFormat.clock(seconds) }
                return reps.isEmpty ? "–" : "\(set.values.reps ?? 0) Wdh."
            }
            .joined(separator: " · ")
    }
}
