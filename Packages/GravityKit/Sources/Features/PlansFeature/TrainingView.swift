import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Aktionen aus dem Training-Tab, die andere Bereiche betreffen. Der AppRouter setzt sie um.
public enum TrainingAction: Hashable, Sendable {
    case startFreeWorkout
    case resumeWorkout
    case addPastWorkout
    case openExercises
    /// Trainingstag eines Plans starten (PL-01, PL-02).
    case startPlanDay(UUID)
    /// Vorlage starten (PL-04).
    case startTemplate(UUID)
}

/// Ziele innerhalb des Training-Tabs.
enum PlanRoute: Hashable {
    case plan(UUID)
}

/// Training-Tab im Bevel-Stil: oben die Woche als Tages-Pillen und die Karte „Als Nächstes“ mit
/// Start-Knopf, darunter Schnellaktionen, Pläne und Vorlagen als Panels
/// (requirements.md, Abschnitt 2.2; PL-01 bis PL-05).
public struct TrainingView: View {
    private let hasActiveWorkout: Bool
    private let repository: any PlanRepository
    private let exerciseRepository: any ExerciseRepository
    private let library: PickerProvider<[Exercise]>
    private let onAction: @MainActor (TrainingAction) -> Void

    @Query(GravityQueries.activePlans) private var plans: [Plan]
    @Query(GravityQueries.templates) private var templates: [WorkoutTemplate]
    @Query(GravityQueries.finishedWorkouts(since: .now.addingTimeInterval(-8 * 86_400))) private var recentWorkouts: [Workout]
    @State private var isCreatingPlan = false
    /// Frisch angelegter Plan, der direkt geöffnet wird.
    @State private var createdPlan: Plan?
    @State private var errorMessage: String?

    public init(
        hasActiveWorkout: Bool,
        repository: any PlanRepository,
        exerciseRepository: any ExerciseRepository,
        library: PickerProvider<[Exercise]>,
        onAction: @escaping @MainActor (TrainingAction) -> Void
    ) {
        self.hasActiveWorkout = hasActiveWorkout
        self.repository = repository
        self.exerciseRepository = exerciseRepository
        self.library = library
        self.onAction = onAction
    }

    public var body: some View {
        GravityScreen("Training") {
            TrainingWeekStrip(workouts: recentWorkouts)
            NextWorkoutCard(next: nextWorkout, canStart: !hasActiveWorkout, onAction: onAction)
            quickActions
        } content: {
            plansSection
            if !templates.isEmpty {
                templatesSection
            }
        }
        .navigationDestination(for: PlanRoute.self) { route in
            destination(for: route)
        }
        .navigationDestination(item: $createdPlan) { plan in
            overview(plan)
        }
        .sheet(isPresented: $isCreatingPlan) {
            NewPlanSheet(repository: repository) { plan in
                Task {
                    // Erst navigieren, wenn das Sheet geschlossen ist.
                    try? await Task.sleep(for: .milliseconds(450))
                    createdPlan = plan
                }
            }
        }
        .errorAlert($errorMessage)
    }

    private var sortedPlans: [Plan] {
        plans.sorted { ($0.lastUsedAt ?? $0.createdAt) > ($1.lastUsedAt ?? $1.createdAt) }
    }

    /// Laufendes Training, sonst der nächste Tag des zuletzt genutzten Plans, sonst frei.
    private var nextWorkout: NextWorkout {
        if hasActiveWorkout { return .running }
        for plan in sortedPlans {
            if let day = repository.nextDay(of: plan) { return .planDay(plan, day) }
        }
        return .free
    }

    private var quickActions: some View {
        ActionChipRow {
            if case .planDay = nextWorkout {
                ActionChip("Freies Training", systemImage: "bolt.fill", color: GravityColor.accent) { onAction(.startFreeWorkout) }
            }
            ActionChip("Nachtragen", systemImage: "clock.arrow.circlepath", color: GravityColor.cardio) { onAction(.addPastWorkout) }
            ActionChip("Übungen", systemImage: "list.bullet", color: GravityColor.strength) { onAction(.openExercises) }
            ActionChip("Neuer Plan", systemImage: "plus", color: GravityColor.highlight) { isCreatingPlan = true }
        }
    }

    private var plansSection: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader("Pläne", actionTitle: String(localized: "Neuer Plan"), systemImage: "plus") { isCreatingPlan = true }
            if plans.isEmpty {
                PanelEmptyState(
                    "Noch keine Pläne",
                    message: "Lege einen Plan mit Trainingstagen an, z. B. Push/Pull/Beine.",
                    systemImage: "list.bullet.rectangle",
                    tint: GravityColor.strength,
                    buttonTitle: String(localized: "Plan anlegen")
                ) {
                    isCreatingPlan = true
                }
            } else {
                GravityPanel {
                    ForEach(sortedPlans) { plan in
                        PlanRow(plan: plan, nextDay: repository.nextDay(of: plan), canStart: !hasActiveWorkout) { day in
                            onAction(.startPlanDay(day.id))
                        }
                    }
                }
            }
        }
    }

    private var templatesSection: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader("Vorlagen")
            GravityPanel {
                ForEach(templates) { template in
                    TemplateRow(template: template, canStart: !hasActiveWorkout) {
                        onAction(.startTemplate(template.id))
                    } onDelete: {
                        do {
                            try repository.delete(template)
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func destination(for route: PlanRoute) -> some View {
        switch route {
        case .plan(let id):
            if let plan = try? repository.plan(withID: id) {
                overview(plan)
            }
        }
    }

    private func overview(_ plan: Plan) -> some View {
        PlanOverviewView(
            plan: plan,
            repository: repository,
            exerciseRepository: exerciseRepository,
            library: library,
            canStart: !hasActiveWorkout
        ) { day in
            onAction(.startPlanDay(day.id))
        }
    }
}
