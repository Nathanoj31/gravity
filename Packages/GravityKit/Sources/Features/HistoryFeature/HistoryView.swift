import Analytics
import DesignSystem
import Domain
import InsightsEngine
import Persistence
import SwiftData
import SwiftUI

/// Aktionen aus dem Verlauf, die das App-Target umsetzt.
public enum HistoryAction {
    case addPastWorkout
    /// Aktion aus der Detailansicht eines Trainings (bearbeiten, wiederholen, als Vorlage sichern).
    case workout(WorkoutDetailAction)
}

/// Verlauf-Tab: oben der Trainingskalender (AN-05) mit Woche, Monat und Jahr als Heatmap der Gym-Trainingstage,
/// darunter alle Trainings nach Monaten gruppiert und das Nachtragen (WO-21).
public struct HistoryView: View {
    private let repository: any WorkoutRepository
    private let onAction: @MainActor (HistoryAction) -> Void

    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @State private var isShowingWrapped = false

    public init(repository: any WorkoutRepository, onAction: @escaping @MainActor (HistoryAction) -> Void) {
        self.repository = repository
        self.onAction = onAction
    }

    public var body: some View {
        Group {
            if workouts.isEmpty {
                PanelEmptyState(
                    "Noch keine Trainings",
                    message: "Abgeschlossene Trainings erscheinen hier. Vergangene Trainings kannst du nachtragen.",
                    systemImage: "calendar",
                    tint: GravityColor.accent,
                    isFramed: false,
                    buttonTitle: String(localized: "Training nachtragen")
                ) {
                    onAction(.addPastWorkout)
                }
                .padding(GravitySpacing.screenHorizontal)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                list
            }
        }
        .background(GravityColor.background)
        .navigationTitle("Verlauf")
        .fullScreenCover(isPresented: $isShowingWrapped) {
            WrappedView().gravityTheme()
        }
        .navigationDestination(for: HistoryRoute.self) { route in
            if case .workout(let id) = route, let workout = workouts.first(where: { $0.id == id }) {
                WorkoutDetailView(workout: workout, repository: repository) { onAction(.workout($0)) }
            }
        }
    }

    private var list: some View {
        let analytics = WorkoutAnalytics(workouts: workouts)
        let gymWorkouts = workouts.filter(\.isGymSession)
        return GravityScreen("Verlauf") {
            TrainingCalendarCard(
                days: analytics.trainingDays,
                digests: analytics.gymDigests,
                workouts: gymWorkouts,
                calendar: TrainingCalendar(calendar: analytics.calendar)
            )
            // Aktionen einer Tab-Startseite stehen im Inhalt, nicht in der Navigationsleiste (Kopfbereich-System).
            ActionChipRow {
                ActionChip("Nachtragen", systemImage: "clock.arrow.circlepath", color: GravityColor.Data.strength) { onAction(.addPastWorkout) }
                ActionChip("Gravity Wrapped", systemImage: "sparkles", color: GravityColor.Data.records) { isShowingWrapped = true }
            }
        } content: {
            ForEach(monthSections, id: \.month) { section in
                VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(GravityFormat.month(section.month))
                            .font(GravityFont.sectionTitle)
                            .foregroundStyle(GravityColor.textPrimary)
                        Spacer()
                        Text(monthSummary(section.workouts))
                            .font(.footnote.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(GravityColor.textTertiary)
                    }
                    .padding(.horizontal, GravitySpacing.xxSmall)
                    WorkoutGroup(workouts: section.workouts)
                }
            }
        }
    }

    /// Kurzfassung eines Monats, z. B. „8 Trainings · 6 h 40 min“.
    private func monthSummary(_ workouts: [Workout]) -> String {
        let duration = workouts.reduce(0) { $0 + $1.duration() }
        return String(localized: "\(workouts.count) Trainings · \(GravityFormat.duration(duration))")
    }

    private var monthSections: [(month: Date, workouts: [Workout])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: workouts) { workout in
            calendar.dateInterval(of: .month, for: workout.startedAt)?.start ?? workout.startedAt
        }
        return grouped.keys.sorted(by: >).map { (month: $0, workouts: grouped[$0] ?? []) }
    }
}

/// Navigationsziele im Verlauf.
public enum HistoryRoute: Hashable {
    case workout(UUID)
}

/// Trainings eines Monats in einem gemeinsamen Panel, getrennt durch feine Linien.
private struct WorkoutGroup: View {
    let workouts: [Workout]

    var body: some View {
        GravityPanel {
            ForEach(workouts) { workout in
                NavigationLink(value: HistoryRoute.workout(workout.id)) {
                    HStack(spacing: GravitySpacing.small) {
                        WorkoutBadge(workout: workout)
                        WorkoutRow(workout: workout)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(GravityColor.textTertiary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Farbiges Symbol links in einer Trainingszeile: Kraft orange, Cardio türkis, Tag des Monats darunter.
private struct WorkoutBadge: View {
    let workout: Workout

    var body: some View {
        let isCardio = workout.totals.volume == 0 && workout.totals.cardioSeconds > 0
        let color = isCardio ? GravityColor.cardio : GravityColor.strength
        VStack(spacing: 2) {
            Image(systemName: isCardio ? "figure.run" : "dumbbell.fill")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(color)
            Text(workout.startedAt.formatted(.dateTime.day()))
                .font(.caption2.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(GravityColor.textSecondary)
        }
        .frame(width: 42, height: 46)
        .background(color.opacity(0.15), in: .rect(cornerRadius: GravityRadius.icon, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// Zeile mit Datum, Titel und Kennzahlen.
struct WorkoutRow: View {
    let workout: Workout

    var body: some View {
        let totals = workout.totals
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(GravityFormat.day(workout.startedAt))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.tint)
                if workout.source == .manual {
                    Text("nachgetragen")
                        .font(.caption)
                        .foregroundStyle(GravityColor.textTertiary)
                }
            }
            Text(workout.displayTitle)
                .font(.body.weight(.medium))
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(2)
            Text("\(GravityFormat.duration(workout.duration())) · \(totals.workingSets) Sätze · \(GravityFormat.volume(totals.volume))")
                .font(.footnote)
                .foregroundStyle(GravityColor.textSecondary)
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    NavigationStack {
        HistoryView(repository: SwiftDataWorkoutRepository(context: container.mainContext)) { _ in }
    }
    .modelContainer(container)
    .gravityTheme()
}
