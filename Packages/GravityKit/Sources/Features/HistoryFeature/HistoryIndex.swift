import Analytics
import DesignSystem
import Domain
import Foundation
import Persistence

/// Fertig aufbereitete Verlaufsliste: Monate, Tage und Zeilen als reine Werte.
///
/// Wird einmal je Änderung am Verlauf gebaut (`AnalyticsCache`) statt bei jedem Neuzeichnen.
/// Die Zeilen lesen danach keine Sätze mehr, darum bleibt das Scrollen auch bei vielen Trainings flüssig.
struct HistoryIndex {
    let months: [HistoryMonth]
    /// Abgebrochene Trainings ohne abgehakten Satz, zum Aufräumen.
    let emptyWorkoutIDs: [UUID]
    let shortSessionCount: Int

    /// - Parameter workouts: Abgeschlossene Trainings, neueste zuerst.
    init(workouts: [Workout], calendar: Calendar = .gravity) {
        let entries = workouts.map(HistoryEntry.init)
        emptyWorkoutIDs = entries.filter(\.isEmpty).map(\.id)
        shortSessionCount = entries.count(where: \.isShort)

        let grouped = Dictionary(grouping: entries) { entry in
            calendar.dateInterval(of: .month, for: entry.startedAt)?.start ?? entry.startedAt
        }
        months = grouped.keys.sorted(by: >).map { month in
            HistoryMonth(month: month, entries: grouped[month] ?? [], calendar: calendar)
        }
    }

    @MainActor
    static func cached(_ workouts: [Workout]) -> HistoryIndex {
        AnalyticsCache.shared.value("history", for: workouts) { HistoryIndex(workouts: $0) }
    }
}

/// Ein Monat im Verlauf mit seiner Kurzfassung.
struct HistoryMonth: Identifiable, Equatable {
    let month: Date
    /// Neueste zuerst.
    let entries: [HistoryEntry]
    /// z. B. „8 Trainingstage · 6 h 40 min“.
    let summary: String

    var id: Date { month }

    init(month: Date, entries: [HistoryEntry], calendar: Calendar = .gravity) {
        self.month = month
        self.entries = entries
        summary = Self.summary(of: entries, calendar: calendar)
    }

    /// Tage mit den sichtbaren Einheiten; Kurzeinheiten auf Wunsch ausgeblendet.
    func days(hidingShortSessions: Bool, calendar: Calendar = .gravity) -> [HistoryDay] {
        let visible = hidingShortSessions ? entries.filter { !$0.isShort } : entries
        return HistoryDay.group(visible, calendar: calendar)
    }

    /// Kurzfassung mit denselben Regeln wie Kalender und Home.
    /// Abgebrochene Trainings und Spaziergänge aus Health zählen nicht mit.
    private static func summary(of entries: [HistoryEntry], calendar: Calendar) -> String {
        let counted = entries.filter(\.countsAsTraining)
        let days = Set(counted.map { calendar.startOfDay(for: $0.startedAt) }).count
        let duration = counted.reduce(0) { $0 + $1.duration }
        guard days > 0 else { return String(localized: "Kein Gym-Training") }
        let daysText = days == 1 ? String(localized: "1 Trainingstag") : String(localized: "\(days) Trainingstage")
        return "\(daysText) · \(GravityFormat.duration(duration))"
    }
}

/// Eine Zeile im Verlauf als Wert: alles, was die Zeile zeigt, einmal ausgerechnet.
struct HistoryEntry: Identifiable, Equatable {
    let id: UUID
    let startedAt: Date
    let duration: TimeInterval
    let title: String
    let details: String
    let tag: String?
    let isEmpty: Bool
    let isShort: Bool
    let isCardio: Bool
    let countsAsTraining: Bool

    init(_ workout: Workout) {
        id = workout.id
        startedAt = workout.startedAt
        duration = workout.duration()
        title = workout.displayTitle
        isEmpty = workout.isEmptySession
        isShort = workout.isShortSession
        isCardio = workout.isCardioSession
        countsAsTraining = workout.countsAsTraining
        details = isEmpty
            ? String(localized: "\(GravityFormat.time(workout.startedAt)) · kein Satz abgehakt")
            : WorkoutRowText.details(for: workout)
        tag = if isEmpty {
            String(localized: "abgebrochen")
        } else if workout.trainingKind == .home {
            String(localized: "zuhause")
        } else if workout.trainingKind == .gtg {
            String(localized: "GtG")
        } else if isShort {
            String(localized: "kurz")
        } else if workout.source == .manual {
            String(localized: "nachgetragen")
        } else {
            nil
        }
    }
}
