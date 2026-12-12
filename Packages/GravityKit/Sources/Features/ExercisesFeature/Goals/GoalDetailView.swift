import Analytics
import Charts
import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Ein Ziel im Detail (AN-17): Verlauf der besten Werte, Ziellinie und gestrichelte Prognose bis zum Ziel.
struct GoalDetailView: View {
    let goalID: UUID
    let repository: any ExerciseRepository

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage(TrainingGoals.storageKey) private var goals = TrainingGoals()
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @State private var editing: GoalEditorRequest?
    @State private var isConfirmingDelete = false

    var body: some View {
        if let goal = goals.items.first(where: { $0.id == goalID }),
           let status = GoalReport.statuses(for: [goal], in: context).first {
            page(status)
        } else {
            DetailScreen(String(localized: "Ziel")) {
                PanelEmptyState("Ziel gelöscht", systemImage: "flag.slash")
            }
        }
    }

    private func page(_ status: GoalStatus) -> some View {
        let kind = status.exercise?.kind
        return DetailScreen(GoalFormat.title(status.goal, exerciseName: status.exercise?.name, kind: kind)) {
            GoalCard(progress: status.progress, exerciseName: status.exercise?.name, kind: kind)
            GoalChart(progress: status.progress, kind: kind)
        } content: {
            infoPanel(status, kind: kind)
            PanelNote(text: explanation(status.goal.metric), systemImage: "info.circle")
            if let exercise = status.exercise {
                exerciseLink(exercise)
            }
        }
        .toolbar {
            MoreMenuToolbarItem {
                Button("Bearbeiten", systemImage: "pencil") { editing = .edit(status.goal) }
                Button("Ziel löschen", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
            }
        }
        .sheet(item: $editing) { request in
            GoalEditorSheet(request: request, repository: repository)
        }
        .confirmationDialog("Ziel löschen?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                goals.remove(goalID)
                dismiss()
            }
        } message: {
            Text("Dein Trainingsverlauf bleibt erhalten.")
        }
    }

    private func infoPanel(_ status: GoalStatus, kind: ExerciseKind?) -> some View {
        GravityPanel(String(localized: "Angaben")) {
            PanelRow(
                String(localized: "Ziel"),
                value: GoalFormat.target(status.goal, kind: kind),
                systemImage: "flag.checkered",
                color: GravityColor.Data.records
            )
            PanelRow(
                String(localized: "Gesetzt am"),
                value: GravityFormat.day(status.goal.createdAt),
                systemImage: "calendar",
                color: GravityColor.textSecondary
            )
            PanelRow(
                String(localized: "Trainings mit Wert"),
                value: "\(status.progress.points.count)",
                systemImage: "chart.dots.scatter",
                color: GravityColor.Data.strength
            )
        }
    }

    private func exerciseLink(_ exercise: Exercise) -> some View {
        NavigationLink {
            ExerciseDetailView(exercise: exercise, repository: repository)
        } label: {
            GravityPanel {
                PanelItem(
                    exercise.name,
                    subtitle: String(localized: "Verlauf und Bestleistungen"),
                    systemImage: "chart.xyaxis.line",
                    tint: GravityColor.Data.strength
                ) {
                    PanelChevron()
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func explanation(_ metric: GoalMetric) -> String {
        switch metric {
        case .load(let reps):
            let repsText = GravityFormat.count(reps, String(localized: "Wdh."), String(localized: "Wdh."))
            return String(localized: "Je Training zählt dein bester sauberer Satz, per Epley auf \(repsText) umgerechnet.")
                + " " + String(localized: "Geschafft ist das Ziel, sobald du das Gewicht wirklich für \(repsText) abhakst.")
        case .reps:
            return String(localized: "Je Training zählt dein Satz mit den meisten sauberen Wdh., ohne Band oder Hilfe.")
        case .hold:
            return String(localized: "Je Training zählt dein längstes sauberes Halten, ohne Band.")
        }
    }
}

/// Beste Werte je Training, Ziellinie und gestrichelte Prognose vom letzten Wert bis zum Ziel.
struct GoalChart: View {
    let progress: GoalProgress
    let kind: ExerciseKind?

    var body: some View {
        if progress.points.count < 2 {
            Text(progress.points.isEmpty
                ? String(localized: "Sobald du die Übung trainierst, siehst du hier deinen Verlauf.")
                : String(localized: "Ab dem zweiten Training erscheint hier dein Verlauf."))
                .font(.gravity(.footnote))
                .foregroundStyle(GravityColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 80, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                HStack(spacing: GravitySpacing.medium) {
                    ChartLegendItem(String(localized: "Ziel \(GoalFormat.target(progress.goal, kind: kind))"), color: GravityColor.Data.records)
                    if case .expected = progress.forecast {
                        ChartLegendItem(String(localized: "Prognose"), color: GravityColor.Data.records.opacity(0.7))
                    }
                }
                chart
                    .frame(height: 200)
                    .accessibilityLabel(Text("Verlauf zum Ziel"))
            }
        }
    }

    private var chart: some View {
        Chart {
            ForEach(progress.points, id: \.date) { point in
                LineMark(x: .value("Datum", point.date), y: .value("Wert", point.value), series: .value("Reihe", "Verlauf"))
                    .foregroundStyle(GravityColor.Data.strength)
                    .interpolationMethod(.monotone)
                PointMark(x: .value("Datum", point.date), y: .value("Wert", point.value))
                    .foregroundStyle(GravityColor.Data.strength)
                    .symbolSize(24)
            }
            if case .expected(let date, _) = progress.forecast, let last = progress.points.last {
                LineMark(x: .value("Datum", last.date), y: .value("Wert", last.value), series: .value("Reihe", "Prognose"))
                    .foregroundStyle(GravityColor.Data.records)
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [4, 4]))
                LineMark(x: .value("Datum", date), y: .value("Wert", progress.goal.target), series: .value("Reihe", "Prognose"))
                    .foregroundStyle(GravityColor.Data.records)
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [4, 4]))
            }
            RuleMark(y: .value("Ziel", progress.goal.target))
                .foregroundStyle(GravityColor.Data.records.opacity(0.6))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 3]))
        }
        .chartYScale(domain: yDomain)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine().foregroundStyle(GravityColor.hairline)
                AxisValueLabel(format: .dateTime.month(.abbreviated).locale(GravityFormat.locale))
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine().foregroundStyle(GravityColor.hairline)
                AxisValueLabel()
            }
        }
    }

    /// Enge Y-Achse wie bei den übrigen Verlaufsdiagrammen, aber immer mit Ziel.
    private var yDomain: ClosedRange<Double> {
        let values = progress.points.map(\.value) + [progress.goal.target]
        let low = values.min() ?? 0
        let high = values.max() ?? 1
        let padding = max((high - low) * 0.12, 1)
        return max(low - padding, 0)...(high + padding)
    }
}
