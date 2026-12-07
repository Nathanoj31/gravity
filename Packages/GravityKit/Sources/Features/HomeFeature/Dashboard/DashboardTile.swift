import Analytics
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import Persistence
import SwiftUI

/// Abschnitt des Home-Dashboards (AN-01).
public enum DashboardSection: String, CaseIterable, Codable, Identifiable, Sendable {
    case strength
    case consistency
    case body
    case cardio

    public var id: Self { self }

    public var title: String {
        switch self {
        case .strength: "Kraft"
        case .consistency: "Regelmäßigkeit"
        case .body: "Körper"
        case .cardio: "Cardio"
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
}

/// Alle Daten, die Kacheln brauchen. Einmal pro Darstellung berechnet und an alle Kacheln gereicht.
@MainActor
struct DashboardData {
    let analytics: WorkoutAnalytics
    /// Körpergewicht, älteste zuerst.
    let bodyWeights: [DatedValue]
    let weeklyTarget: Int
    let now: Date

    var thisWeek: DateInterval {
        analytics.week(containing: now)
    }

    /// Trainingstage dieser Woche gegen das Wochenziel.
    var weeklyGoal: WeeklyGoalProgress {
        analytics.weeklyGoal(target: weeklyTarget, now: now)
    }

    var lastWeek: DateInterval {
        analytics.week(containing: thisWeek.start.addingTimeInterval(-86_400))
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
    func destination(_ data: DashboardData) -> DashboardDestination?
    func makeView(_ data: DashboardData) -> AnyView
}

extension DashboardTile {
    func destination(_ data: DashboardData) -> DashboardDestination? {
        nil
    }
}
