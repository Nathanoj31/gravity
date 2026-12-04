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
                ContentUnavailableView {
                    Label("Noch keine Trainings", systemImage: "calendar")
                } description: {
                    Text("Abgeschlossene Trainings erscheinen hier. Vergangene Trainings kannst du nachtragen.")
                } actions: {
                    Button("Training nachtragen") { onAction(.addPastWorkout) }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                list
            }
        }
        .background(GravityColor.background)
        .navigationTitle("Verlauf")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Training nachtragen", systemImage: "plus") { onAction(.addPastWorkout) }
            }
            if !workouts.isEmpty {
                ToolbarItem(placement: .secondaryAction) {
                    Button("Gravity Wrapped", systemImage: "sparkles") { isShowingWrapped = true }
                }
            }
        }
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
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: GravitySpacing.large) {
                TrainingCalendarCard(
                    days: analytics.trainingDays,
                    digests: analytics.gymDigests,
                    workouts: gymWorkouts,
                    calendar: TrainingCalendar(calendar: analytics.calendar)
                )

                ForEach(monthSections, id: \.month) { section in
                    VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                        Text(GravityFormat.month(section.month))
                            .font(.headline)
                            .foregroundStyle(GravityColor.textPrimary)
                            .padding(.leading, GravitySpacing.xxSmall)
                        WorkoutGroup(workouts: section.workouts)
                    }
                }
            }
            .padding(.horizontal, GravitySpacing.screenHorizontal)
            .padding(.bottom, GravitySpacing.xLarge)
        }
        .scrollIndicators(.hidden)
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

/// Trainings eines Monats auf einer gemeinsamen Fläche, getrennt durch feine Linien.
private struct WorkoutGroup: View {
    let workouts: [Workout]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(workouts.enumerated()), id: \.element.id) { index, workout in
                if index > 0 {
                    CardDivider().padding(.leading, GravitySpacing.medium)
                }
                NavigationLink(value: HistoryRoute.workout(workout.id)) {
                    HStack(spacing: GravitySpacing.small) {
                        WorkoutRow(workout: workout)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(GravityColor.textTertiary)
                    }
                    .padding(.horizontal, GravitySpacing.medium)
                    .padding(.vertical, GravitySpacing.small)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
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
