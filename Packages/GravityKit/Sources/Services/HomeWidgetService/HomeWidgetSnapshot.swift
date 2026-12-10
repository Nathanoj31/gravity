import Domain
import Foundation
import InsightsEngine

/// Was das Home-Widget von der App braucht (SY-06). Die App schreibt es in den gemeinsamen App-Group-Bereich,
/// das Widget liest es beim Zeichnen.
///
/// Gespeichert werden Trainingstage statt fertiger Zahlen: So stimmen Wochenziel und Serie auch nach
/// einem Wochenwechsel, ohne dass die App dafür laufen muss.
public struct HomeWidgetSnapshot: Codable, Hashable, Sendable {
    /// Tage mit mindestens einem gezählten Training (`Workout.countsAsTraining`), Tagesbeginn.
    public var trainingDays: [Date]
    /// Wochenziel an Trainingstagen.
    public var weeklyTarget: Int
    /// Gym-Auslastung anzeigen (Einstellung „Gym-Auslastung“).
    public var showsOccupancy: Bool
    /// Club-ID für die Auslastung.
    public var clubID: String
    public var updatedAt: Date
    /// Geplante Ruhetage als `PlannedRestDays.storage`; optional, damit ältere Stände lesbar bleiben.
    public var restDays: String?
    /// Nächster Tag des Splits für das Widget „Heute“; optional, damit ältere Stände lesbar bleiben.
    public var upNext: HomeWidgetUpNext?
    /// Zusammengesetztes Wochenziel als `WeeklyGoalPlan.storage`; ohne zählt die Serie nur Gym-Tage.
    public var goalPlan: String?
    /// Erledigte Bausteine je Tag (`ActivityLog.storage`), für Serie und Zuhause-Tage.
    public var activities: [String: [String]]?

    public init(trainingDays: [Date], weeklyTarget: Int, showsOccupancy: Bool, clubID: String, updatedAt: Date = .now) {
        self.trainingDays = trainingDays
        self.weeklyTarget = max(weeklyTarget, 1)
        self.showsOccupancy = showsOccupancy
        self.clubID = clubID
        self.updatedAt = updatedAt
    }

    /// - Parameter workoutDates: Startzeiten aller gezählten Trainings; mehrere am selben Tag werden zusammengefasst.
    public init(
        workoutDates: [Date],
        weeklyTarget: Int,
        showsOccupancy: Bool,
        clubID: String,
        calendar: Calendar = .gravity,
        updatedAt: Date = .now
    ) {
        let days = Set(workoutDates.map { calendar.startOfDay(for: $0) }).sorted()
        self.init(trainingDays: days, weeklyTarget: weeklyTarget, showsOccupancy: showsOccupancy, clubID: clubID, updatedAt: updatedAt)
    }

    /// Serie und Wochenziel zum Zeitpunkt `now`, mit denselben Regeln wie im Home-Tab.
    public func status(now: Date, calendar: Calendar = .gravity) -> HomeWidgetStatus {
        let restDays = PlannedRestDays(storage: restDays ?? "")
        let log = activities.map { ActivityLog(storage: $0, calendar: calendar) }
        let gymStreak = StreakCalculator(weeklyTarget: weeklyTarget, restDays: restDays, calendar: calendar)
            .streaks(for: trainingDays, now: now)
        // Mit Wochenziel-Raster gilt dieselbe Serien-Regel wie im Home-Tab (Gym voll + Zuhause-Anteil).
        let streak = if let goalPlan, let log {
            WeeklyGoalRule(plan: WeeklyGoalPlan(storage: goalPlan, legacyGymTarget: weeklyTarget), restDays: restDays, calendar: calendar)
                .streaks(log: log, now: now)
        } else {
            gymStreak
        }
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        let week = calendar.dateInterval(of: .weekOfYear, for: now)
        let weekdays: [Bool] = (0..<7).map { offset in
            guard let start = week?.start, let day = calendar.date(byAdding: .day, value: offset, to: start) else { return false }
            return trainingDays.contains { calendar.isDate($0, inSameDayAs: day) }
        }
        let homeWeekdays: [Bool] = (0..<7).map { offset in
            guard let log, let start = week?.start, let day = calendar.date(byAdding: .day, value: offset, to: start) else { return false }
            return log.didHome(on: day, calendar: calendar)
        }
        return HomeWidgetStatus(
            goal: WeeklyGoalProgress(
                days: gymStreak.thisWeek,
                sessions: gymStreak.thisWeek,
                target: max(StreakCalculator(weeklyTarget: weeklyTarget, restDays: restDays, calendar: calendar)
                    .target(forWeekStarting: weekStart), 1)
            ),
            streakWeeks: streak.current,
            trainedWeekdays: weekdays,
            homeWeekdays: homeWeekdays
        )
    }
}

/// Fertige Werte für die Darstellung im Widget.
public struct HomeWidgetStatus: Hashable, Sendable {
    public var goal: WeeklyGoalProgress
    /// Wochen in Folge mit erreichtem Ziel.
    public var streakWeeks: Int
    /// Montag bis Sonntag der laufenden Woche: an welchen Tagen trainiert wurde.
    public var trainedWeekdays: [Bool]
    /// Montag bis Sonntag: Tage mit Zuhause- oder GtG-Einheit.
    public var homeWeekdays: [Bool]

    public init(goal: WeeklyGoalProgress, streakWeeks: Int, trainedWeekdays: [Bool], homeWeekdays: [Bool] = Array(repeating: false, count: 7)) {
        self.goal = goal
        self.streakWeeks = streakWeeks
        self.trainedWeekdays = trainedWeekdays
        self.homeWeekdays = homeWeekdays
    }
}

/// Nächster Tag des Splits wie auf der Home-Karte „Heute: Pull“ (`UpNextPlanDay`), für das Widget „Heute“.
public struct HomeWidgetUpNext: Codable, Hashable, Sendable {
    public var planName: String
    public var dayName: String
    /// Startet den Tag per Deep Link `gravity://plantag/<id>`.
    public var dayID: UUID
    public var exerciseCount: Int
    /// Arbeitssätze ohne Aufwärmen.
    public var setCount: Int
    /// Heute schon trainierter Tag des Plans, z. B. „Push“; gilt nur am Tag `doneDate`.
    public var doneName: String?
    public var doneDate: Date?

    public init(
        planName: String,
        dayName: String,
        dayID: UUID,
        exerciseCount: Int,
        setCount: Int,
        doneName: String? = nil,
        doneDate: Date? = nil
    ) {
        self.planName = planName
        self.dayName = dayName
        self.dayID = dayID
        self.exerciseCount = exerciseCount
        self.setCount = setCount
        self.doneName = doneName
        self.doneDate = doneDate
    }

    /// Name des heute schon trainierten Tags, falls `now` noch derselbe Tag ist.
    public func doneToday(now: Date, calendar: Calendar = .gravity) -> String? {
        guard let doneName, let doneDate, calendar.isDate(doneDate, inSameDayAs: now) else { return nil }
        return doneName
    }

    /// Deep Link, der den Tag in der App startet.
    public var startURL: URL? {
        URL(string: "gravity://plantag/\(dayID.uuidString)")
    }
}
