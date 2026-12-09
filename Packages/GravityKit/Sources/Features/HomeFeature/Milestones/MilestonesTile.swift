import DesignSystem
import Foundation
import InsightsEngine
import SwiftUI

/// Abzeichen im Dashboard (AN-16): Anzahl, das neueste Abzeichen und die letzten Medaillen.
/// Ein neues Abzeichen steht eine Woche lang ruhig als „Neu“ in der Unterzeile, ohne Animation.
struct MilestonesTile: DashboardTile {
    let id = "milestones"
    let title = "Abzeichen"
    let section = DashboardSection.consistency
    let summary = "Erreichte Meilensteine wie das 100. Training, 10 Tonnen in einer Woche oder der erste Muscle-up."

    func destination(_ data: DashboardData) -> DashboardDestination? {
        .route(.milestones)
    }

    func makeView(_ data: DashboardData) -> AnyView {
        let achieved = data.milestones.achieved
        let latest = achieved.first
        let subtitle: String
        var subtitleColor: Color?
        if let latest, latest.isRecent(now: data.now) {
            subtitle = "Neu: \(latest.definition.title)"
            subtitleColor = latest.definition.category.color
        } else if let next = data.milestones.next {
            subtitle = "Nächstes: \(next.definition.title)"
        } else {
            subtitle = latest?.definition.title ?? "Noch keins erreicht"
        }
        return AnyView(GravityTile(
            title: title,
            value: "\(achieved.count)",
            subtitle: subtitle,
            subtitleColor: subtitleColor,
            accent: GravityColor.Data.records
        ) {
            VStack {
                Spacer(minLength: 0)
                HStack(spacing: -6) {
                    ForEach(achieved.prefix(4)) { milestone in
                        BadgeMedal(
                            systemImage: milestone.definition.systemImage,
                            color: milestone.definition.category.color,
                            isAchieved: true,
                            size: 30
                        )
                        .background(GravityColor.surface, in: .circle)
                    }
                    Spacer(minLength: 0)
                }
            }
        })
    }
}
