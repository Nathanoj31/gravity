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
        .fullScreenCover(item: $wrappedYear) { item in
            WrappedView(year: item.year).gravityTheme()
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
                WrappedTeaser(year: year) { wrappedYear = WrappedYear(year: year) }
            }
            if !emptySessions.isEmpty || !shortSessions.isEmpty {
                HistoryCleanupPanel(
                    emptyCount: emptySessions.count,
                    shortCount: shortSessions.count,
                    hidesShortSessions: $hidesShortSessions
                ) { isConfirmingCleanup = true }
            }
            ForEach(monthSections.filter { !visible($0.workouts).isEmpty }, id: \.month) { section in
                VStack(alignment: .leading, spacing: GravitySpacing.small) {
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
                    ForEach(HistoryDay.group(visible(section.workouts))) { day in
                        HistoryDaySection(day: day)
                    }
                }
            }
        }
    }

    /// Trainings, die in der Liste stehen: Kurzeinheiten nur, wenn sie nicht ausgeblendet sind.
    private func visible(_ workouts: [Workout]) -> [Workout] {
        hidesShortSessions ? workouts.filter { !$0.isShortSession } : workouts
    }

    /// Live geloggte Trainings unter 5 Minuten.
    private var shortSessions: [Workout] {
        workouts.filter(\.isShortSession)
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
