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
    @State private var isConfirmingCleanup = false
    @State private var errorMessage: String?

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
                    tint: GravityColor.Data.strength,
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
        .confirmationDialog(
            cleanupTitle,
            isPresented: $isConfirmingCleanup,
            titleVisibility: .visible
        ) {
            Button("Leere Trainings löschen", role: .destructive, action: deleteEmptySessions)
        } message: {
            Text("Trainings ohne abgehakten Satz zählen nirgends mit. Löschen räumt nur den Verlauf auf.")
        }
        .errorAlert($errorMessage)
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
        return GravityScreen("Verlauf") {
            TrainingCalendarCard(
                days: analytics.trainingDays,
                digests: analytics.digests,
                workouts: analytics.workouts.reversed(),
                calendar: TrainingCalendar(calendar: analytics.calendar)
            )
            // Aktionen einer Tab-Startseite stehen im Inhalt, nicht in der Navigationsleiste (Kopfbereich-System).
            ActionChipRow {
                ActionChip("Nachtragen", systemImage: "clock.arrow.circlepath", color: GravityColor.Data.strength) { onAction(.addPastWorkout) }
                ActionChip("Gravity Wrapped", systemImage: "sparkles", color: GravityColor.Data.records) { isShowingWrapped = true }
            }
        } content: {
            if !emptySessions.isEmpty {
                EmptySessionsHint(count: emptySessions.count) { isConfirmingCleanup = true }
            }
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

    /// Kurzfassung eines Monats mit denselben Regeln wie Kalender und Home, z. B. „8 Trainingstage · 6 h 40 min“.
    /// Abgebrochene Trainings und Spaziergänge aus Health zählen nicht mit.
    private func monthSummary(_ workouts: [Workout]) -> String {
        let counted = workouts.filter(\.countsAsTraining)
        let days = Set(counted.map { Calendar.gravity.startOfDay(for: $0.startedAt) }).count
        let duration = counted.reduce(0) { $0 + $1.duration() }
        guard days > 0 else { return String(localized: "Kein Gym-Training") }
        let daysText = days == 1 ? String(localized: "1 Trainingstag") : String(localized: "\(days) Trainingstage")
        return "\(daysText) · \(GravityFormat.duration(duration))"
    }

    /// Abgebrochene Trainings ohne einen abgehakten Satz.
    private var emptySessions: [Workout] {
        workouts.filter(\.isEmptySession)
    }

    private var cleanupTitle: String {
        emptySessions.count == 1
            ? String(localized: "1 leeres Training löschen?")
            : String(localized: "\(emptySessions.count) leere Trainings löschen?")
    }

    private func deleteEmptySessions() {
        do {
            for workout in emptySessions {
                try repository.delete(workout)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private var monthSections: [(month: Date, workouts: [Workout])] {
        let calendar = Calendar.gravity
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
///
/// Mehrere Trainings am selben Tag stehen direkt untereinander und zeigen zusätzlich die Uhrzeit.
private struct WorkoutGroup: View {
    let workouts: [Workout]

    var body: some View {
        let sharedDays = Self.daysWithSeveralSessions(workouts)
        GravityPanel {
            ForEach(workouts) { workout in
                NavigationLink(value: HistoryRoute.workout(workout.id)) {
                    HStack(spacing: GravitySpacing.small) {
                        WorkoutBadge(workout: workout)
                        WorkoutRow(workout: workout, showsTime: sharedDays.contains(Calendar.gravity.startOfDay(for: workout.startedAt)))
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

private extension WorkoutGroup {
    static func daysWithSeveralSessions(_ workouts: [Workout]) -> Set<Date> {
        let counts = Dictionary(grouping: workouts) { Calendar.gravity.startOfDay(for: $0.startedAt) }
        return Set(counts.filter { $0.value.count > 1 }.keys)
    }
}

/// Hinweis über der Liste, wenn es abgebrochene Trainings ohne Sätze gibt.
private struct EmptySessionsHint: View {
    let count: Int
    let onCleanUp: () -> Void

    var body: some View {
        GravityPanel {
            HStack(spacing: GravitySpacing.small) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(count == 1 ? "1 abgebrochenes Training" : "\(count) abgebrochene Trainings")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(GravityColor.textPrimary)
                    Text("Ohne abgehakten Satz, zählen nicht mit")
                        .font(.footnote)
                        .foregroundStyle(GravityColor.textSecondary)
                }
                Spacer(minLength: GravitySpacing.small)
                Button("Aufräumen", action: onCleanUp)
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.plain)
                    .foregroundStyle(GravityColor.Action.secondary)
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
///
/// Abgebrochene Trainings ohne Satz sind als solche markiert und abgeblendet.
struct WorkoutRow: View {
    let workout: Workout
    /// Uhrzeit zeigen, z. B. wenn am selben Tag mehrere Trainings waren.
    var showsTime = false

    var body: some View {
        let totals = workout.totals
        let isEmpty = workout.isEmptySession
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(dateText)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GravityColor.textSecondary)
                if isEmpty {
                    Text("abgebrochen")
                        .font(.caption)
                        .foregroundStyle(GravityColor.textTertiary)
                } else if workout.source == .manual {
                    Text("nachgetragen")
                        .font(.caption)
                        .foregroundStyle(GravityColor.textTertiary)
                }
            }
            Text(workout.displayTitle)
                .font(.body.weight(.medium))
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(2)
            Text(isEmpty ? String(localized: "Kein Satz abgehakt · zählt nicht mit") : detailText(totals))
                .font(.footnote)
                .foregroundStyle(GravityColor.textSecondary)
        }
        .padding(.vertical, 2)
        .opacity(isEmpty ? 0.6 : 1)
    }

    private var dateText: String {
        let day = GravityFormat.day(workout.startedAt)
        return showsTime ? "\(day) · \(GravityFormat.time(workout.startedAt))" : day
    }

    private func detailText(_ totals: WorkoutTotals) -> String {
        var parts = [GravityFormat.duration(workout.duration())]
        if totals.workingSets > 0 {
            parts.append(totals.workingSets == 1 ? String(localized: "1 Satz") : String(localized: "\(totals.workingSets) Sätze"))
        }
        if totals.volume > 0 {
            parts.append(GravityFormat.volume(totals.volume))
        }
        return parts.joined(separator: " · ")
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
