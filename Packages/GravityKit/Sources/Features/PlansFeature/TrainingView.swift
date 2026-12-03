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
    case day(UUID)
}

/// Training-Tab: Training starten oder fortsetzen, Pläne mit nächstem fälligen Tag, Vorlagen, Übungen
/// (requirements.md, Abschnitt 2.2; PL-01 bis PL-05).
public struct TrainingView: View {
    private let hasActiveWorkout: Bool
    private let repository: any PlanRepository
    private let picker: PickerProvider<Exercise>
    private let onAction: @MainActor (TrainingAction) -> Void

    @Query(GravityQueries.activePlans) private var plans: [Plan]
    @Query(GravityQueries.templates) private var templates: [WorkoutTemplate]
    @State private var isCreatingPlan = false
    @State private var errorMessage: String?

    public init(
        hasActiveWorkout: Bool,
        repository: any PlanRepository,
        picker: PickerProvider<Exercise>,
        onAction: @escaping @MainActor (TrainingAction) -> Void
    ) {
        self.hasActiveWorkout = hasActiveWorkout
        self.repository = repository
        self.picker = picker
        self.onAction = onAction
    }

    public var body: some View {
        GravityScreen("Training") {
            TileGrid {
                if hasActiveWorkout {
                    tile("Training fortsetzen", systemImage: "play.fill", color: GravityColor.accentDefault, action: .resumeWorkout)
                } else {
                    tile("Freies Training", systemImage: "bolt.fill", color: GravityColor.accentDefault, action: .startFreeWorkout)
                }
                tile("Nachtragen", systemImage: "clock.arrow.circlepath", color: GravityColor.cardio, action: .addPastWorkout)
                tile("Übungen", systemImage: "list.bullet", color: GravityColor.strength, action: .openExercises)
            }
            plansSection
            if !templates.isEmpty {
                templatesSection
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Neuer Plan", systemImage: "plus") { isCreatingPlan = true }
            }
        }
        .navigationDestination(for: PlanRoute.self) { route in
            destination(for: route)
        }
        .sheet(isPresented: $isCreatingPlan) {
            NewPlanSheet(repository: repository)
        }
        .errorAlert($errorMessage)
    }

    private var sortedPlans: [Plan] {
        plans.sorted { ($0.lastUsedAt ?? $0.createdAt) > ($1.lastUsedAt ?? $1.createdAt) }
    }

    private var plansSection: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader("Pläne")
            if plans.isEmpty {
                Button {
                    isCreatingPlan = true
                } label: {
                    ContentUnavailableView(
                        "Noch keine Pläne",
                        systemImage: "list.bullet.rectangle",
                        description: Text("Tippe hier, um einen Plan mit Trainingstagen anzulegen, z. B. Push/Pull/Beine.")
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, GravitySpacing.medium)
                    .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            ForEach(sortedPlans) { plan in
                PlanCard(plan: plan, nextDay: repository.nextDay(of: plan), canStart: !hasActiveWorkout) { day in
                    onAction(.startPlanDay(day.id))
                }
            }
        }
    }

    private var templatesSection: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader("Vorlagen")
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

    @ViewBuilder
    private func destination(for route: PlanRoute) -> some View {
        switch route {
        case .plan(let id):
            if let plan = try? repository.plan(withID: id) {
                PlanEditorView(plan: plan, repository: repository)
            }
        case .day(let id):
            if let day = try? repository.planDay(withID: id) {
                PlanDayEditorView(day: day, repository: repository, picker: picker)
            }
        }
    }

    private func tile(_ title: String, systemImage: String, color: Color, action: TrainingAction) -> some View {
        Button {
            onAction(action)
        } label: {
            QuickAccessTile(title, systemImage: systemImage, color: color)
        }
        .buttonStyle(.plain)
    }
}
