import DesignSystem
import SwiftUI

/// Home-Tab: Schnellzugriff oben, darunter das Kachel-Dashboard (requirements.md, Abschnitt 2.2).
///
/// Stand M0: Die Kacheln zeigen Beispieldaten, um das Design-System auf dem iPhone zu prüfen.
/// Echte Auswertungen und die `DashboardTile`-Registrierung folgen in M5.
public struct HomeView: View {
    private let onAction: @MainActor (HomeAction) -> Void

    public init(onAction: @escaping @MainActor (HomeAction) -> Void) {
        self.onAction = onAction
    }

    public var body: some View {
        GravityScreen("Home") {
            quickAccess
            previewNotice
            strengthSection
            bodySection
            recoverySection
        }
    }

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

    private var previewNotice: some View {
        Label("Beispieldaten: Echte Auswertungen folgen, sobald Trainings geloggt werden.", systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(GravityColor.textSecondary)
    }

    private var strengthSection: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader("Kraft")
            TileGrid {
                GravityTile(
                    title: "Volumen",
                    value: "12.450 kg",
                    subtitle: "+8 % zur Vorwoche",
                    subtitleColor: GravityColor.recovery,
                    accent: GravityColor.strength
                ) {
                    MiniBarChart(values: HomeSampleData.weeklyVolume, color: GravityColor.strength)
                }
                GravityTile(
                    title: "Bankdrücken 1RM",
                    value: "101 kg",
                    subtitle: "Bestwert",
                    subtitleColor: GravityColor.warning,
                    accent: GravityColor.strength
                ) {
                    MiniLineChart(
                        values: HomeSampleData.benchOneRepMax,
                        comparison: HomeSampleData.benchOneRepMaxComparison,
                        color: GravityColor.strength
                    )
                }
            }
        }
    }

    private var bodySection: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader("Körper")
            TileGrid {
                GravityTile(title: "Gewicht", value: "81,6 kg", subtitle: "Ø 7 Tage", accent: GravityColor.body) {
                    MiniLineChart(values: HomeSampleData.bodyWeight, color: GravityColor.body)
                }
                GravityTile(title: "Trainings", value: "3 / 4", subtitle: "Wochenziel", accent: GravityColor.accentDefault) {
                    VStack {
                        Spacer()
                        MiniProgressBar(fraction: 0.75, color: GravityColor.accentDefault)
                    }
                }
            }
        }
    }

    private var recoverySection: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader("Regeneration")
            TileGrid {
                ForEach(HomeSampleData.recovery) { muscle in
                    GravityTile(
                        title: muscle.name,
                        value: "\(muscle.percent) %",
                        subtitle: "erholt",
                        accent: GravityColor.recovery
                    ) {
                        VStack {
                            Spacer()
                            SegmentGauge(
                                fraction: Double(muscle.percent) / 100,
                                color: GravityColor.recovery(percent: Double(muscle.percent))
                            )
                        }
                    }
                }
            }
        }
    }
}

/// Feste Beispielwerte für M0, bis echte Auswertungen existieren.
enum HomeSampleData {
    static let weeklyVolume: [Double] = [9_800, 11_200, 10_400, 12_100, 11_500, 12_450]
    static let benchOneRepMax: [Double] = [92, 94, 95, 94, 98, 101]
    static let benchOneRepMaxComparison: [Double] = [95, 95, 95, 95, 95, 95]
    static let bodyWeight: [Double] = [82.4, 82.1, 81.9, 82.0, 81.7, 81.6]
    static let recovery: [RecoverySample] = [
        RecoverySample(name: "Brust", percent: 40),
        RecoverySample(name: "Rücken", percent: 90),
        RecoverySample(name: "Beine", percent: 70),
        RecoverySample(name: "Schultern", percent: 100),
    ]

    struct RecoverySample: Identifiable {
        let name: String
        let percent: Int

        var id: String { name }
    }
}

#Preview {
    NavigationStack {
        HomeView { _ in }
    }
    .gravityTheme()
}
