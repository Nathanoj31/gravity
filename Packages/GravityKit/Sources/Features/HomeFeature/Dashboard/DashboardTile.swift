import Analytics
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import Persistence
import SwiftUI

/// Abschnitt des Home-Dashboards (AN-01).
public enum DashboardSection: String, CaseIterable, Codable, Identifiable, Sendable {
    /// Bereitschaft (AN-20) steht oben: Sie entscheidet, wie hart das heutige Training wird.
    case readiness
    case strength
    case consistency
    case body
    case cardio
    case fitness
    case nutritionSleep

    public var id: Self { self }

    public var title: String {
        switch self {
        case .readiness: "Bereitschaft"
        case .strength: "Kraft"
        case .consistency: "Regelmäßigkeit"
        case .body: "Körper"
        case .cardio: "Cardio"
        case .fitness: "Herz & Fitness"
        case .nutritionSleep: "Ernährung & Schlaf"
        }
    }
}

/// Wohin eine Kachel beim Antippen führt.
enum DashboardDestination: Hashable {
    /// Auswertung innerhalb des Home-Tabs.
    case route(HomeRoute)
    /// Bereich außerhalb des Features; der AppRouter setzt das um.
    case action(HomeAction)
}

/// Auswertungen, die der Home-Tab selbst anzeigt.
enum HomeRoute: Hashable {
    case weeklyReview
    case calendar
    case trainingTime
    case muscleVolume
    case comparison
    case gymOccupancy
    case milestones
    case sleep
    case nutrition
    case weeklyGoal
}

/// Alle Daten, die Kacheln brauchen. Einmal pro Darstellung berechnet und an alle Kacheln gereicht.
@MainActor
struct DashboardData {
    let analytics: WorkoutAnalytics
    /// Körpergewicht, älteste zuerst.
    let bodyWeights: [DatedValue]
    /// Zusammengesetztes Wochenziel (Gym + Zuhause), Ruhetage und GtG-Tagesziel.
    let goalContext: WeeklyGoalContext
    /// Werte aus Apple Health für „Herz & Fitness“; `nil` ohne Health-Abgleich oder solange sie laden.
    var fitness: FitnessHealthData?
    /// Abzeichen (AN-16), aus dem gemeinsamen Cache.
    let milestones: MilestoneReport
    /// Protein-Ziel in Gramm pro Tag (Einstellungen › Apple Health).
    var proteinGoal = Double(NutritionGoals.defaultProteinGoal)
    /// Kalorien-Ziel in kcal pro Tag.
    var energyGoal = Double(NutritionGoals.defaultEnergyGoal)
    let now: Date

    var thisWeek: DateInterval {
        analytics.week(containing: now)
    }

    /// Gym-Ziel an Trainingstagen (Teil „Gym“ des Wochenziels).
    var weeklyTarget: Int {
        max(goalContext.plan.gymTarget, 1)
    }

    /// Geplante Ruhetage: senken das Wochenziel bei längeren Pausen und brechen die Serie nicht.
    var restDays: PlannedRestDays {
        goalContext.restDays
    }

    /// Gym-Trainingstage dieser Woche gegen das Gym-Ziel.
    var weeklyGoal: WeeklyGoalProgress {
        analytics.weeklyGoal(target: weeklyTarget, restDays: restDays, now: now)
    }

    /// Alle Bausteine des Wochenziels dieser Woche (Gym, Handstand, Samstag, GtG).
    var goal: CompositeGoalProgress {
        analytics.weeklyGoal(goalContext, now: now)
    }

    /// Serie in Wochen nach dem zusammengesetzten Wochenziel, geplante Ruhetage eingerechnet.
    var streaks: StreakResult {
        analytics.streaks(goalContext, now: now)
    }

    var lastWeek: DateInterval {
        analytics.week(containing: thisWeek.start.addingTimeInterval(-86_400))
    }

    /// Die letzten 7 Tage bis einschließlich heute und die 7 Tage davor, jeweils aufsummiert je Tag
    /// (Bevel-Linie „gegen Vorwoche“).
    ///
    /// Ein rollendes Fenster statt der Kalenderwoche, damit heute immer ganz rechts liegt und der
    /// Endpunkt am Ende der Linie sitzt – auch am Montag. Beide Reihen haben immer 7 Punkte.
    func cumulativeWeeks(_ entries: [DatedValue]) -> (current: [Double], previous: [Double]) {
        let calendar = analytics.calendar
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        let currentStart = calendar.date(byAdding: .day, value: -7, to: tomorrow) ?? tomorrow
        let previousStart = calendar.date(byAdding: .day, value: -7, to: currentStart) ?? currentStart
        return (
            CumulativeWeek.values(entries, week: DateInterval(start: currentStart, end: tomorrow), calendar: calendar),
            CumulativeWeek.values(entries, week: DateInterval(start: previousStart, end: currentStart), calendar: calendar)
        )
    }
}

/// Eine Kachel im Home-Dashboard (architecture.md, Abschnitt 6: „Neue Auswertungs-Kachel“).
///
/// Neue Kacheln implementieren dieses Protokoll und werden in `DashboardTiles.all` registriert.
/// Abschnitt, Ein- und Ausblenden sowie die Reihenfolge funktionieren dann automatisch.
@MainActor
protocol DashboardTile {
    /// Stabile Kennung; wird für die gespeicherte Reihenfolge verwendet und darf sich nicht ändern.
    var id: String { get }
    var title: String { get }
    var section: DashboardSection { get }
    /// Ein bis zwei Sätze, was die Kachel zeigt und woraus sie berechnet wird. Steht im Bearbeiten-Modus.
    var summary: String { get }
    /// Volle Breite statt halber Kachel im Raster, z. B. „Ernährung“ mit zwei Werten nebeneinander.
    var isWide: Bool { get }
    func destination(_ data: DashboardData) -> DashboardDestination?
    func makeView(_ data: DashboardData) -> AnyView
}

extension DashboardTile {
    var isWide: Bool {
        false
    }

    func destination(_ data: DashboardData) -> DashboardDestination? {
        nil
    }
}
