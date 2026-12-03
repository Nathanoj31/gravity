import Analytics
import DesignSystem
import Domain
import GymOccupancyService
import InsightsEngine
import Persistence
import ProgressionEngine
import SwiftData
import SwiftUI

/// Home-Tab: Schnellzugriff oben, Deload-Hinweis und darunter das Kachel-Dashboard
/// (requirements.md, Abschnitt 2.2; AN-01, AN-13).
public struct HomeView: View {
    private let onAction: @MainActor (HomeAction) -> Void

    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @Query(GravityQueries.bodyMeasurements) private var measurements: [BodyMeasurement]
    @Query(GravityQueries.activePlans) private var plans: [Plan]
    @AppStorage(AnalyticsSettings.weeklyTargetKey) private var weeklyTarget = AnalyticsSettings.defaultWeeklyTarget
    @AppStorage("dashboard.deloadDismissedUntil") private var deloadDismissedUntil: Double = 0
    @AppStorage(GymSettings.isOccupancyEnabledKey) private var showsOccupancy = true
    @State private var layout = DashboardLayout.load()
    @State private var isEditing = false
    @State private var occupancy: GymOccupancyModel

    public init(occupancy: any GymOccupancyProviding, onAction: @escaping @MainActor (HomeAction) -> Void) {
        _occupancy = State(initialValue: GymOccupancyModel(provider: occupancy))
        self.onAction = onAction
    }

    public var body: some View {
        let data = DashboardData(
            analytics: WorkoutAnalytics(workouts: workouts),
            bodyWeights: measurements.filter { $0.kind == .bodyWeight }.map { DatedValue(date: $0.date, value: $0.value) },
            weeklyTarget: weeklyTarget,
            now: .now
        )
        GravityScreen("Home") {
            quickAccess
            if showsOccupancy {
                NavigationLink(value: HomeRoute.gymOccupancy) {
                    GymOccupancyCard(model: occupancy)
                }
                .buttonStyle(.plain)
            }
            deloadHint(data)
            if workouts.isEmpty {
                Label("Die Kacheln füllen sich, sobald du Trainings loggst.", systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(GravityColor.textSecondary)
            }
            ForEach(layout.orderedSections.filter { !layout.hiddenSections.contains($0) }) { section in
                let tiles = layout.tiles(in: section, from: DashboardTiles.all)
                if !tiles.isEmpty {
                    VStack(alignment: .leading, spacing: GravitySpacing.small) {
                        SectionHeader(section.title) { isEditing = true }
                        TileGrid {
                            ForEach(tiles, id: \.id) { tile in
                                tileView(tile, data: data)
                            }
                        }
                    }
                }
            }
            Button("Dashboard bearbeiten", systemImage: "slider.horizontal.3") { isEditing = true }
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity)
        }
        .navigationDestination(for: HomeRoute.self) { destination(for: $0) }
        .sheet(isPresented: $isEditing) {
            DashboardEditor(layout: $layout)
        }
        .onChange(of: layout) { _, newValue in newValue.save() }
        .task(id: showsOccupancy) {
            if showsOccupancy { await occupancy.load() }
        }
    }

    // MARK: - Abschnitte

    private var quickAccess: some View {
        TileGrid {
            quickAccessButton("Freies Training", systemImage: "bolt.fill", color: GravityColor.accentDefault, action: .startFreeWorkout)
            quickAccessButton("Pläne", systemImage: "list.bullet.rectangle.fill", color: GravityColor.strength, action: .openPlans)
            quickAccessButton("Gewicht eintragen", systemImage: "scalemass.fill", color: GravityColor.body, action: .logBodyWeight)
            quickAccessButton("Cardio starten", systemImage: "figure.run", color: GravityColor.cardio, action: .startCardio)
        }
    }

    private func quickAccessButton(_ title: String, systemImage: String, color: Color, action: HomeAction) -> some View {
        Button {
            onAction(action)
        } label: {
            QuickAccessTile(title, systemImage: systemImage, color: color)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func tileView(_ tile: any DashboardTile, data: DashboardData) -> some View {
        switch tile.destination(data) {
        case .route(let route):
            NavigationLink(value: route) { tile.makeView(data) }
                .buttonStyle(.plain)
        case .action(let action):
            Button { onAction(action) } label: { tile.makeView(data) }
                .buttonStyle(.plain)
        case nil:
            tile.makeView(data)
        }
    }

    /// Deload-Hinweis (AN-13). Ausblenden gilt eine Woche.
    @ViewBuilder
    private func deloadHint(_ data: DashboardData) -> some View {
        if data.now.timeIntervalSince1970 > deloadDismissedUntil,
           let reason = data.analytics.deloadReasons(plans: plans, now: data.now).first {
            HStack(alignment: .top, spacing: GravitySpacing.small) {
                Image(systemName: "battery.50percent")
                    .font(.title3)
                    .foregroundStyle(GravityColor.warning)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Zeit für einen Deload?")
                        .font(.subheadline.weight(.semibold))
                    Text(reason.message)
                        .font(.footnote)
                        .foregroundStyle(GravityColor.textSecondary)
                    Text("Eine Woche mit etwa halbem Volumen hilft bei der Erholung. Nur ein Vorschlag.")
                        .font(.caption)
                        .foregroundStyle(GravityColor.textTertiary)
                }
                Spacer(minLength: 0)
                Button("Ausblenden", systemImage: "xmark") {
                    deloadDismissedUntil = data.now.addingTimeInterval(7 * 86_400).timeIntervalSince1970
                }
                .labelStyle(.iconOnly)
                .foregroundStyle(GravityColor.textSecondary)
            }
            .padding(GravitySpacing.medium)
            .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        }
    }

    @ViewBuilder
    private func destination(for route: HomeRoute) -> some View {
        switch route {
        case .weeklyReview: WeeklyReviewView()
        case .calendar: CalendarHeatmapView()
        case .trainingTime: TrainingTimeView()
        case .muscleVolume: MuscleVolumeView()
        case .comparison: ComparisonView()
        case .gymOccupancy: GymOccupancyView(model: occupancy)
        }
    }
}

#Preview {
    NavigationStack {
        HomeView(occupancy: PreviewOccupancyService()) { _ in }
    }
    .modelContainer(PreviewData.makeContainer())
    .gravityTheme()
}
