import Analytics
import DesignSystem
import Domain
import Persistence
import ProgressionEngine
import SwiftData
import SwiftUI

/// Bibliothek im Training-Tab als drei Kacheln nebeneinander (Variante 8A, 09.12.2026):
/// Übungen im Katalog, geschaffte Skill-Stufen und offene Ziele. Eigene View mit eigenen Abfragen,
/// damit der Skill-Stand nicht bei jedem Neuzeichnen des ganzen Tabs gerechnet wird.
struct LibraryTiles: View {
    let onAction: @MainActor (TrainingAction) -> Void

    @Query(GravityQueries.activeExercises) private var exercises: [Exercise]
    @AppStorage(TrainingGoals.storageKey) private var goals = TrainingGoals()

    var body: some View {
        let skills = SkillReport(exercises: exercises.filter { $0.skillStageRaw != nil }).skills
        let stages = skills.reduce(0) { $0 + $1.stages.count }
        let achieved = skills.reduce(0) { $0 + $1.achievedCount }
        let openGoals = goals.items.count { !$0.isAchieved }
        HStack(spacing: GravitySpacing.xSmall) {
            LibraryTile(title: String(localized: "Übungen"), value: "\(exercises.count)", caption: String(localized: "im Katalog")) {
                onAction(.openExercises)
            }
            LibraryTile(
                title: String(localized: "Skills"),
                value: "\(achieved)",
                unit: "/\(stages)",
                caption: String(localized: "Stufen")
            ) {
                onAction(.openSkills)
            }
            LibraryTile(
                title: String(localized: "Ziele"),
                value: "\(openGoals)",
                caption: openGoals == 0 ? String(localized: "Ziel setzen") : String(localized: "offen")
            ) {
                onAction(.openGoals)
            }
        }
    }
}

/// Kleine Kachel im Bevel-Stil: weißer Titel mit Pfeil, Zahl, graue Unterzeile.
private struct LibraryTile: View {
    let title: String
    let value: String
    var unit: String?
    let caption: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
                HStack(spacing: GravitySpacing.xxSmall) {
                    Text(title)
                        .font(.gravity(.subheadline, weight: .semibold))
                        .foregroundStyle(GravityColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Image(systemName: "arrow.right")
                        .font(.gravity(.caption, weight: .medium))
                        .foregroundStyle(GravityColor.textTertiary)
                }
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text(value)
                        .font(GravityFont.tileValue)
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.textPrimary)
                    if let unit {
                        Text(unit)
                            .font(.gravity(.subheadline, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.top, GravitySpacing.xxSmall)
                Text(caption)
                    .font(.gravity(.caption))
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(GravitySpacing.small)
            .panelSurface()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}
