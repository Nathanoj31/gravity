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
    @AppStorage("history.hidesShortSessions") private var hidesShortSessions = false
    @State private var wrappedYear: WrappedYear?
    @State private var wrappedMonth: ReviewMonth?
    @State private var isConfirmingCleanup = false
    /// Anzahl beim Tippen auf „Aufräumen“, damit der Dialog-Titel nicht bei jedem Zeichnen rechnet.
    @State private var pendingCleanupCount = 0
    @State private var errorMessage: String?

    public init(repository: any WorkoutRepository, onAction: @escaping @MainActor (HistoryAction) -> Void) {
        self.repository = repository
        self.onAction = onAction
    }

    public var body: some View {
        // Kalender und Liste rechnen beim ersten Zeichnen: so lange zeigt der Tab sofort ein Skeleton.
        SkeletonGate(.list, title: "Verlauf") {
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
        .fullScreenCover(item: $wrappedYear) { item in
            WrappedView(year: item.year) { wrappedYear = nil }
                .gravityTheme()
        }
        .fullScreenCover(item: $wrappedMonth) { month in
            WrappedView(month: month) { wrappedMonth = nil }
                .gravityTheme()
        }
        .navigationDestination(for: HistoryRoute.self) { route in
            if case .workout(let id) = route, let workout = workouts.first(where: { $0.id == id }) {
                WorkoutDetailView(workout: workout, repository: repository) { onAction(.workout($0)) }
            }
        }
    }

    private var list: some View {
        let analytics = WorkoutAnalytics.cached(workouts)
        let index = self.index
        return GravityScreen("Verlauf") {
            TrainingCalendarCard(
                days: analytics.trainingDays,
                homeDays: analytics.activityLog(gtgSetsPerDay: 1).homeDays,
                digests: analytics.digests,
                // Gezählte Gym-Trainings und Zuhause-/GtG-Einheiten mit Inhalt, für die Liste unter dem Kalender.
                workouts: analytics.allWorkouts.filter { $0.countsAsTraining || ($0.trainingKind != .gym && !$0.isEmptySession) }.reversed(),
                calendar: TrainingCalendar(calendar: analytics.calendar),
                reviewYears: Set(analytics.reviewYears),
                onOpenWrapped: { wrappedYear = WrappedYear(year: $0) }
            )
            // Aktionen einer Tab-Startseite stehen im Inhalt, nicht in der Navigationsleiste (Kopfbereich-System).
            ActionChipRow {
                ActionChip("Nachtragen", systemImage: "clock.arrow.circlepath", color: GravityColor.Data.strength) { onAction(.addPastWorkout) }
            }
        } content: {
            // Wrapped nur dort, wo ein Jahresrückblick Sinn ergibt: im Dezember und Januar.
            if let year = WrappedYear.seasonalYear(available: analytics.reviewYears) {
                WrappedTeaser(year: year, summary: WrappedTeaser.summary(year: year, digests: analytics.digests)) {
                    wrappedYear = WrappedYear(year: year)
                }
            }
            // Monats-Wrapped in der ersten Woche des neuen Monats (AN-22); sonst über „Story“ am Monat.
            if let month = MonthWrappedTeaser.seasonalMonth(available: analytics.reviewMonths) {
                MonthWrappedTeaser(month: month, summary: MonthWrappedTeaser.summary(month: month, digests: analytics.digests)) {
                    wrappedMonth = month
                }
            }
            if !index.emptyWorkoutIDs.isEmpty || index.shortSessionCount > 0 {
                HistoryCleanupPanel(
                    emptyCount: index.emptyWorkoutIDs.count,
                    shortCount: index.shortSessionCount,
                    hidesShortSessions: $hidesShortSessions
                ) {
                    pendingCleanupCount = index.emptyWorkoutIDs.count
                    isConfirmingCleanup = true
                }
            }
            // Lazy: Nur sichtbare Monate werden gebaut, auch bei hunderten Trainings aus Health.
            LazyVStack(alignment: .leading, spacing: GravitySpacing.large) {
                ForEach(index.months) { month in
                    let days = month.days(hidingShortSessions: hidesShortSessions)
                    if !days.isEmpty {
                        HistoryMonthSection(month: month, days: days) { wrappedMonth = $0 }
                    }
                }
            }
        }
    }

    /// Fertige Liste aus dem Cache: Monate, Tage und Zeilen als Werte.
    private var index: HistoryIndex {
        HistoryIndex.cached(workouts)
    }

    /// Abgebrochene Trainings ohne einen abgehakten Satz.
    private var emptySessions: [Workout] {
        let ids = Set(index.emptyWorkoutIDs)
        return workouts.filter { ids.contains($0.id) }
    }

    private var cleanupTitle: String {
        pendingCleanupCount == 1
            ? String(localized: "1 leeres Training löschen?")
            : String(localized: "\(pendingCleanupCount) leere Trainings löschen?")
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
}

/// Jahr, für das Gravity Wrapped geöffnet wird.
struct WrappedYear: Identifiable {
    let year: Int

    var id: Int { year }

    /// Im Dezember das laufende Jahr, im Januar das Vorjahr, sonst keins – sofern es dafür Trainings gibt.
    static func seasonalYear(available: [Int], now: Date = .now, calendar: Calendar = .gravity) -> Int? {
        let month = calendar.component(.month, from: now)
        let year = calendar.component(.year, from: now)
        let candidate: Int? = switch month {
        case 12: year
        case 1: year - 1
        default: nil
        }
        return candidate.flatMap { available.contains($0) ? $0 : nil }
    }
}

/// Navigationsziele im Verlauf.
public enum HistoryRoute: Hashable {
    case workout(UUID)
}

#Preview {
    let container = PreviewData.makeContainer()
    NavigationStack {
        HistoryView(repository: SwiftDataWorkoutRepository(context: container.mainContext)) { _ in }
    }
    .modelContainer(container)
    .gravityTheme()
}
