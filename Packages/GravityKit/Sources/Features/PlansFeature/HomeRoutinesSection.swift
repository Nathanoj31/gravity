import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Abschnitt „Zuhause“ im Training-Tab: je Zuhause-Vorlage eine Kachel mit Wochenstand und „Starten“
/// (Jonathans Wahl 3B, 10.12.2026). Handstand öffnet den Halte-Timer, die Samstagseinheit ein Training.
struct HomeRoutinesSection: View {
    /// Trainings der letzten Tage; gezählt wird nur die laufende Woche.
    let workouts: [Workout]
    let plan: WeeklyGoalPlan
    let canStart: Bool
    let onStart: @MainActor (HomeRoutine) -> Void
    var now: Date = .now

    private let columns = [GridItem(.flexible(), spacing: GravitySpacing.small), GridItem(.flexible(), spacing: GravitySpacing.small)]

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader("Zuhause")
            LazyVGrid(columns: columns, spacing: GravitySpacing.small) {
                ForEach(HomeRoutine.builtIn) { routine in
                    tile(routine)
                }
            }
        }
    }

    private func tile(_ routine: HomeRoutine) -> some View {
        let activity = GoalActivity.routine(routine.id)
        let isStartable = canStart || routine == .handstand
        return Button {
            onStart(routine)
        } label: {
            VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
                Image(systemName: activity.systemImage)
                    .font(.gravity(.title3, weight: .semibold))
                    .foregroundStyle(activity.color)
                Text(routine.name)
                    .font(.gravity(.headline))
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.top, GravitySpacing.xxSmall)
                Text(status(routine))
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(1)
                Text("Starten ›")
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(isStartable ? activity.color : GravityColor.textTertiary)
                    .padding(.top, GravitySpacing.xSmall)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(GravitySpacing.medium)
            .panelSurface()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!isStartable)
        .accessibilityHint(String(localized: "\(routine.name) starten"))
    }

    /// „3/5 diese Woche“, bei Ziel 1 „Sa offen“ bzw. „erledigt“, ohne Ziel die Zahl dieser Woche.
    private func status(_ routine: HomeRoutine) -> String {
        let done = doneDays(routine)
        let target = plan.target(for: .routine(routine.id))
        if target == 1 {
            if done >= 1 { return String(localized: "Diese Woche erledigt") }
            let weekdays = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
            if let day = plan.rows.first(where: { $0.activity == .routine(routine.id) })?.weekdays.first {
                return String(localized: "\(weekdays[day]) offen")
            }
        }
        if target > 0 { return String(localized: "\(done)/\(target) diese Woche") }
        return done == 0 ? String(localized: "Nicht im Wochenziel") : String(localized: "\(done)× diese Woche")
    }

    private func doneDays(_ routine: HomeRoutine) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        let days = workouts
            .filter { $0.routineID == routine.id && $0.trainingKind == .home && !$0.isEmptySession && week.contains($0.startedAt) }
            .map { calendar.startOfDay(for: $0.startedAt) }
        return Set(days).count
    }
}
