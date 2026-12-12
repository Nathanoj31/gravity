import Analytics
import DesignSystem
import Domain
import Foundation
import InsightsEngine
import Persistence
import SwiftData
import SwiftUI

/// Alle Abzeichen nach Bereichen (AN-16): erreichte farbig mit Datum, offene grau mit Fortschritt.
///
/// Skill-Abzeichen wie „Erster Muscle-up“ erscheinen erst, wenn der Skill begonnen ist,
/// damit die Seite nicht mit zwölf grauen Skills beginnt.
struct MilestonesView: View {
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @Query(GravityQueries.skillExercises) private var skillExercises: [Exercise]
    @AppStorage(AnalyticsSettings.weeklyTargetKey) private var weeklyTarget = AnalyticsSettings.defaultWeeklyTarget
    @AppStorage(WeeklyGoalPlan.storageKey) private var goalStorage = ""
    @AppStorage(PlannedRestDays.storageKey) private var restDaysStorage = ""
    @AppStorage(GtGSettings.storageKey) private var gtgSettings: Data?
    @State private var selection: Milestone?

    private var goalContext: WeeklyGoalContext {
        WeeklyGoalContext(planStorage: goalStorage, restDaysStorage: restDaysStorage, gtgSettings: gtgSettings, legacyGymTarget: weeklyTarget)
    }

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: GravitySpacing.small, alignment: .top)]

    var body: some View {
        SkeletonGate(.list, title: "Abzeichen", backdrop: .starField) {
            page
        }
    }

    @ViewBuilder private var page: some View {
        let report = MilestoneReport.cached(
            workouts,
            exercises: skillExercises,
            goal: goalContext
        )
        let visible = report.visible
        GravityScreen(String(localized: "Abzeichen"), backdrop: .starField) {
            MilestonesHero(achieved: report.achieved.count, total: visible.count, next: report.next)
        } content: {
            ForEach(MilestoneCategory.allCases) { category in
                let items = visible.filter { $0.definition.category == category }
                if !items.isEmpty {
                    VStack(alignment: .leading, spacing: GravitySpacing.small) {
                        SectionHeader(category.title)
                        LazyVGrid(columns: columns, spacing: GravitySpacing.medium) {
                            ForEach(items) { milestone in
                                Button { selection = milestone } label: {
                                    MilestoneCell(milestone: milestone)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(GravitySpacing.medium)
                        .panelSurface()
                    }
                }
            }
            if report.startedSkillIDs.isEmpty {
                Label(
                    "Skill-Abzeichen wie „Erster Muscle-up“ erscheinen, sobald du einen Skill trainierst.",
                    systemImage: "info.circle"
                )
                .font(.gravity(.footnote))
                .foregroundStyle(GravityColor.textSecondary)
            }
        }
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $selection) { milestone in
            MilestoneDetailSheet(milestone: milestone)
                .presentationDetents([.height(340)])
                .gravitySheet()
        }
    }
}

// MARK: - Bausteine

/// Kopf im Skills-Look: Anzahl erreichter Abzeichen und das nächste mit Fortschrittsbalken.
private struct MilestonesHero: View {
    let achieved: Int
    let total: Int
    let next: Milestone?

    var body: some View {
        HeroCount("\(achieved)", unit: String(localized: "von \(total) Abzeichen"))
        if let next {
            VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                HStack {
                    Text("Als Nächstes: \(next.definition.title)")
                        .font(.gravity(.subheadline, weight: .semibold))
                        .foregroundStyle(GravityColor.textPrimary)
                    Spacer()
                    Text(MilestoneText.progress(next))
                        .font(.gravity(.subheadline))
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.textSecondary)
                }
                MiniProgressBar(fraction: next.progress, color: next.definition.category.color)
            }
        }
    }
}

/// Ein Abzeichen im Raster: Medaille, Titel, darunter Datum oder Fortschritt.
private struct MilestoneCell: View {
    let milestone: Milestone

    var body: some View {
        VStack(spacing: GravitySpacing.xSmall) {
            BadgeMedal(
                systemImage: milestone.definition.systemImage,
                color: milestone.definition.category.color,
                isAchieved: milestone.isAchieved,
                progress: milestone.progress
            )
            Text(milestone.definition.title)
                .font(.gravity(.footnote, weight: .semibold))
                .foregroundStyle(milestone.isAchieved ? GravityColor.textPrimary : GravityColor.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text(MilestoneText.status(milestone))
                .font(.gravity(.caption))
                .monospacedDigit()
                .foregroundStyle(GravityColor.textTertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Erklärung eines Abzeichens als kleines Sheet.
private struct MilestoneDetailSheet: View {
    let milestone: Milestone
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: GravitySpacing.small) {
                BadgeMedal(
                    systemImage: milestone.definition.systemImage,
                    color: milestone.definition.category.color,
                    isAchieved: milestone.isAchieved,
                    progress: milestone.progress,
                    size: 88
                )
                Text(milestone.definition.title)
                    .font(.gravity(.title3, weight: .bold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .multilineTextAlignment(.center)
                Text(milestone.definition.detail)
                    .font(.gravity(.subheadline))
                    .foregroundStyle(GravityColor.textSecondary)
                    .multilineTextAlignment(.center)
                Text(milestone.isAchieved ? MilestoneText.status(milestone) : "Stand: \(MilestoneText.progress(milestone))")
                    .font(.gravity(.subheadline, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(milestone.isAchieved ? milestone.definition.category.color : GravityColor.textPrimary)
                    .padding(.top, GravitySpacing.xxSmall)
            }
            .padding(.horizontal, GravitySpacing.large)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .toolbar {
                CloseToolbarItem { dismiss() }
            }
        }
    }
}

// MARK: - Texte

/// Texte zu Abzeichen, gemeinsam für Übersicht und Kachel.
enum MilestoneText {
    /// „Erreicht am 12.03.2026“ bzw. Fortschritt „37 / 50“.
    static func status(_ milestone: Milestone) -> String {
        if let date = milestone.achievedAt {
            return GravityFormat.day(date)
        }
        if case .firstSkillRep = milestone.definition.metric {
            return String(localized: "Noch offen")
        }
        return progress(milestone)
    }

    /// Aktueller Wert gegen Zielwert, in der Einheit des Abzeichens.
    static func progress(_ milestone: Milestone) -> String {
        let definition = milestone.definition
        let current = min(milestone.current, definition.threshold)
        switch definition.metric {
        case .weekVolume, .totalVolume:
            return "\(GravityFormat.volume(current)) / \(GravityFormat.volume(definition.threshold))"
        case .streakWeeks:
            return "\(Int(current)) / \(GravityFormat.count(Int(definition.threshold), "Woche", "Wochen"))"
        case .firstSkillRep:
            return milestone.isAchieved ? "1 / 1" : "0 / 1"
        case .trainings, .records, .skillStages, .completedSkills:
            return "\(Int(current)) / \(Int(definition.threshold))"
        }
    }
}

#Preview {
    NavigationStack {
        MilestonesView()
    }
    .modelContainer(PreviewData.makeContainer())
    .gravityTheme()
}
