import Domain
import SwiftUI

/// Wochenziel einstellen als Wochenraster Mo–So (Jonathans Wahl 2D, 10.12.2026).
///
/// Je Baustein (Gym, Samstag, Handstand, GtG) eine Zeile; Tippen auf einen Tag plant ihn ein oder aus.
/// Das Ziel eines Bausteins ist die Zahl seiner Tage. Liest und schreibt `WeeklyGoalPlan` selbst über `@AppStorage`,
/// damit Einstellungen, Home und Kalender dieselbe Seite öffnen können.
public struct WeeklyGoalEditor: View {
    @AppStorage(WeeklyGoalPlan.storageKey) private var storage = ""
    @AppStorage(WeeklyGoalPlan.legacyGymTargetKey) private var legacyGymTarget = 3
    @AppStorage(HomeCalisthenics.enabledKey) private var isCalisthenicsOn = false
    private let showsStreakRules: Bool

    /// - Parameter showsStreakRules: Regel für die Serie darunter (im Intro aus).
    public init(showsStreakRules: Bool = true) {
        self.showsStreakRules = showsStreakRules
    }

    public var body: some View {
        let plan = WeeklyGoalPlan(storage: storage, legacyGymTarget: legacyGymTarget)
        GravityPanel(
            String(localized: "Meine Woche"),
            footer: String(localized: "Die Tage sind ein Plan, keine Pflicht. Gezählt wird, wie oft du etwas in der Woche erledigst.")
        ) {
            WeeklyGoalGrid(plan: plan, activities: HomeCalisthenics.goalActivities(isEnabled: isCalisthenicsOn)) { activity, weekday in
                var changed = plan
                changed.toggle(activity, weekday: weekday)
                save(changed, previous: plan)
            }
            .padding(.vertical, GravitySpacing.xSmall)
            .gravityHaptic(.selection, trigger: storage)
            PanelNote(text: String(localized: "Ergibt: \(plan.summary)"))
        }

        // Ohne Zuhause-Bausteine zählt für die Serie nur das Gym-Ziel.
        if showsStreakRules && isCalisthenicsOn {
            streakRules(plan)
        }
    }

    private func streakRules(_ plan: WeeklyGoalPlan) -> some View {
        GravityPanel(
            String(localized: "Serie"),
            footer: String(localized: """
                Eine Woche zählt für die Serie, wenn das Gym-Ziel voll erreicht ist und die Zuhause-Einheiten \
                zusammen mindestens diesen Anteil schaffen. Geplante Ruhetage senken die Ziele.
                """)
        ) {
            PanelStepperRow(
                title: String(localized: "Zuhause mindestens"),
                systemImage: "house.fill",
                tint: GravityColor.Data.home,
                value: Binding(
                    get: { Int((plan.homeShare * 100).rounded()) },
                    set: { percent in
                        var changed = plan
                        changed.homeShare = Double(percent) / 100
                        save(changed, previous: plan)
                    }
                ),
                range: 50...100,
                step: 10
            ) { "\($0) %" }
        }
    }

    private func save(_ plan: WeeklyGoalPlan, previous: WeeklyGoalPlan) {
        var plan = plan
        plan.applyChanges(from: previous, now: .now, calendar: WeeklyGoalPlan.calendar)
        storage = plan.storage
        legacyGymTarget = max(plan.gymTarget, 1)
    }
}

/// Eigene Seite mit dem Wochenraster, z. B. aus Home oder dem Kalender.
public struct WeeklyGoalEditorScreen: View {
    public init() {}

    public var body: some View {
        DetailScreen(String(localized: "Wochenziel")) {
            WeeklyGoalEditor()
        }
        .panelIconStyle(.tinted)
    }
}

/// Raster Bausteine × Wochentage mit Punkten in der Farbe des Bausteins.
struct WeeklyGoalGrid: View {
    let plan: WeeklyGoalPlan
    let activities: [GoalActivity]
    let onToggle: (GoalActivity, Int) -> Void

    private let labels = ["M", "D", "M", "D", "F", "S", "S"]

    var body: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: GravitySpacing.small) {
            GridRow {
                Color.clear.frame(width: 1, height: 1)
                ForEach(WeeklyGoalPlan.weekdays, id: \.self) { weekday in
                    Text(labels[weekday])
                        .font(.gravity(.caption, weight: .semibold))
                        .foregroundStyle(GravityColor.textTertiary)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(activities) { activity in
                GridRow {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(activity.shortName)
                            .font(.gravity(.subheadline, weight: .semibold))
                            .foregroundStyle(GravityColor.textPrimary)
                        Text(targetText(activity))
                            .font(.gravity(.caption))
                            .foregroundStyle(GravityColor.textSecondary)
                            .monospacedDigit()
                    }
                    .frame(minWidth: 72, alignment: .leading)
                    .gridColumnAlignment(.leading)
                    ForEach(WeeklyGoalPlan.weekdays, id: \.self) { weekday in
                        dayButton(activity, weekday: weekday)
                    }
                }
            }
        }
    }

    private func targetText(_ activity: GoalActivity) -> String {
        let target = plan.target(for: activity)
        return target == 0 ? String(localized: "aus") : String(localized: "\(target)× pro Woche")
    }

    private func dayButton(_ activity: GoalActivity, weekday: Int) -> some View {
        let isOn = plan.isPlanned(activity, weekday: weekday)
        return Button {
            onToggle(activity, weekday)
        } label: {
            ZStack {
                Circle()
                    .fill(isOn ? activity.color : GravityColor.surfaceElevated.opacity(0.6))
                    .frame(width: isOn ? 14 : 8, height: isOn ? 14 : 8)
            }
            .frame(maxWidth: .infinity, minHeight: 34)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(activity.name), \(labels[weekday])")
        .accessibilityValue(isOn ? String(localized: "geplant") : String(localized: "nicht geplant"))
        .animation(.snappy, value: isOn)
    }
}

#Preview {
    NavigationStack {
        WeeklyGoalEditorScreen()
    }
    .preferredColorScheme(.dark)
}
