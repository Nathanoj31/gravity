import AppIntents
import Foundation
import LiveActivityService
import Persistence

/// Kurzbefehl „Training starten“, optional mit Plan-Tag (SY-03).
///
/// Für den NFC-Sticker im Gym: In der Kurzbefehle-App eine Automation „NFC-Tag → Training starten“ anlegen.
/// Startet nicht still im Hintergrund, sondern öffnet Gravity mit dem Start-Dialog (bzw. dem laufenden Training).
struct StartWorkoutIntent: AppIntent {
    static let title: LocalizedStringResource = "Training starten"
    static let description = IntentDescription("Öffnet Gravity und startet ein Training, frei oder mit einem Tag aus deinem Plan.")
    static let openAppWhenRun = true

    @Parameter(title: "Plan-Tag")
    var planDay: PlanDayEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Training starten mit \(\.$planDay)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        LaunchRequests.shared.requestWorkout(planDay.map { .planDay($0.id) } ?? .free)
        return .result()
    }
}

/// Ein Tag aus einem aktiven Plan, auswählbar im Kurzbefehl.
struct PlanDayEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Plan-Tag"
    static let defaultQuery = PlanDayQuery()

    let id: UUID
    let name: String
    let planName: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(planName)")
    }
}

struct PlanDayQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [PlanDayEntity] {
        let all = await MainActor.run { IntentDataSource.planDays() }
        return all.filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [PlanDayEntity] {
        await MainActor.run { IntentDataSource.planDays() }
    }
}

/// Zugriff der Intents auf die Datenbank. Der `AppContainer` setzt das Repository beim Start.
@MainActor
enum IntentDataSource {
    static var plans: (any PlanRepository)?

    static func planDays() -> [PlanDayEntity] {
        let active = (try? Self.plans?.plans()) ?? []
        return active.flatMap { plan in
            (plan.days ?? [])
                .sorted { $0.order < $1.order }
                .map { PlanDayEntity(id: $0.id, name: $0.name, planName: plan.name) }
        }
    }
}

/// Kurzbefehle, die ohne Einrichtung in der Kurzbefehle-App und in Spotlight erscheinen.
struct GravityShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartWorkoutIntent(),
            phrases: [
                "Training starten mit \(.applicationName)",
                "\(.applicationName) Training starten",
            ],
            shortTitle: "Training starten",
            systemImageName: "dumbbell.fill"
        )
    }
}

/// Bindet die Live-Activity-Intents aus dem Package in die App ein.
struct GravityAppIntentsPackage: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] {
        [LiveActivityIntentsPackage.self]
    }
}
