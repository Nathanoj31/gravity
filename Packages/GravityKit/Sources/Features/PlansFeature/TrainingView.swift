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
    /// Skill-Baum mit Progressionen und Max-Tests (CA-05, CA-09).
    case openSkills
    /// Ziele mit Prognose (AN-17).
    case openGoals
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
/// dem einzigen Start-Knopf, leisen Nebenwegen (frei, nachtragen) und dem Wochenstand als Fußzeile. Darunter Pläne mit
/// Fortschritt und Menü, Vorlagen und die Bibliothek mit dem Übungskatalog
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
    /// Plan, der geöffnet wird: frisch angelegt, dupliziert oder über das Menü gewählt.
    @State private var openedPlan: Plan?
    @State private var planToDelete: Plan?
    @State private var errorMessage: String?
    /// Geplante Ruhetage (Urlaub, krank): senken das Wochenziel bei längeren Pausen und brechen die Serie nicht.
    @AppStorage(PlannedRestDays.storageKey) private var restDaysStorage = ""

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
        SkeletonGate(.list, title: "Training") {
            page
        }
    }

    @ViewBuilder private var page: some View {
        let week = TrainingWeek(workouts: recentWorkouts, restDays: PlannedRestDays(storage: restDaysStorage))
        GravityScreen("Training") {
            DayPillStrip(days: week.days, onToggleRestDay: toggleRestDay)
            NextWorkoutCard(next: nextWorkout, canStart: !hasActiveWorkout, weekSummary: week.summary, onAction: onAction)
        } content: {
            plansSection
            if !templates.isEmpty {
                templatesSection
            }
            librarySection
        }
        .navigationDestination(for: PlanRoute.self) { route in
            destination(for: route)
        }
        .navigationDestination(item: $openedPlan) { plan in
            overview(plan)
        }
        .sheet(isPresented: $isCreatingPlan) {
            NewPlanSheet(repository: repository) { plan in
                Task {
                    // Erst navigieren, wenn das Sheet geschlossen ist.
                    try? await Task.sleep(for: .milliseconds(450))
                    openedPlan = plan
                }
            }
        }
        .confirmationDialog(
            "„\(planToDelete?.name ?? "")“ löschen?",
            isPresented: Binding { planToDelete != nil } set: { if !$0 { planToDelete = nil } },
            titleVisibility: .visible
        ) {
            Button("Löschen", role: .destructive) {
                if let plan = planToDelete {
                    run { try repository.delete(plan) }
                }
            }
        } message: {
            Text("Bisherige Trainings bleiben im Verlauf erhalten.")
        }
        .errorAlert($errorMessage)
    }

    private func toggleRestDay(_ day: DayPillStrip.Day) {
        var restDays = PlannedRestDays(storage: restDaysStorage)
        restDays.set(!day.isRestDay, on: day.id, calendar: Calendar(identifier: .gregorian))
        withAnimation(.snappy) { restDaysStorage = restDays.storage }
    }

    private var sortedPlans: [Plan] {
        plans.sorted { ($0.lastUsedAt ?? $0.createdAt) > ($1.lastUsedAt ?? $1.createdAt) }
    }

    /// Laufendes Training, sonst der nächste Tag des zuletzt genutzten Plans, sonst frei.
    private var nextWorkout: NextWorkout {
        if hasActiveWorkout { return .running }
        // Dieselbe Regel wie die Karte „Heute“ auf Home.
        if let upNext = UpNextPlanDay.find(in: plans) { return .planDay(upNext.plan, upNext.day) }
        return .free
    }

    private var plansSection: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader("Pläne", actionTitle: String(localized: "Neuer Plan"), systemImage: "plus") { isCreatingPlan = true }
            if plans.isEmpty {
                PanelEmptyState(
                    "Noch keine Pläne",
                    message: "Lege einen Plan mit Trainingstagen an, z. B. Push/Pull/Beine.",
                    systemImage: "list.bullet.rectangle",
                    tint: GravityColor.Data.strength,
                    buttonTitle: String(localized: "Plan anlegen")
                ) {
                    isCreatingPlan = true
                }
            } else {
                // Pläne sind eigenständige Objekte → je eine Karte (design-system.md, Abschnitt 4).
                GravityCardStack {
                    ForEach(sortedPlans) { plan in
                        GravityCard {
                            PlanRow(
                                plan: plan,
                                nextDay: repository.nextDay(of: plan),
                                onOpen: { openedPlan = plan },
                                onDuplicate: { duplicate(plan) },
                                onDelete: { planToDelete = plan }
                            )
                        }
                    }
                }
                GravityPanel {
                    PanelButtonRow(
                        title: String(localized: "Neuer Plan aus Vorlage"),
                        subtitle: String(localized: "Push/Pull/Beine, Oberkörper/Unterkörper, Ganzkörper …"),
                        systemImage: "rectangle.stack.badge.plus",
                        tint: GravityColor.textSecondary
                    ) {
                        isCreatingPlan = true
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

    /// Übungskatalog: kein Trainingsstart, darum eigener Abschnitt statt Schnellaktion.
    private var librarySection: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader("Bibliothek")
            GravityPanel {
                PanelButtonRow(
                    title: String(localized: "Übungen"),
                    subtitle: String(localized: "Katalog, eigene Übungen und Verlauf je Übung"),
                    systemImage: "list.bullet",
                    tint: GravityColor.Data.strength
                ) {
                    onAction(.openExercises)
                }
                PanelButtonRow(
                    title: String(localized: "Skills"),
                    subtitle: String(localized: "Calisthenics-Stufen, Skill-Baum und Max-Tests"),
                    systemImage: "sparkles",
                    tint: GravityColor.highlight
                ) {
                    onAction(.openSkills)
                }
                PanelButtonRow(
                    title: String(localized: "Ziele"),
                    subtitle: String(localized: "Z. B. 100 kg Bank oder Front Lever 10 s, mit Prognose"),
                    systemImage: "flag.checkered",
                    tint: GravityColor.Data.records
                ) {
                    onAction(.openGoals)
                }
            }
        }
    }

    private func duplicate(_ plan: Plan) {
        var copy: Plan?
        run { copy = try repository.duplicate(plan) }
        openedPlan = copy
    }

    private func run(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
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
