import Analytics
import DesignSystem
import Domain
import Persistence
import RecoveryEngine
import StrengthEngine
import SwiftData
import SwiftUI

/// Was die Muskelkarte zeigt (BO-04).
enum MuscleMapMode: String, CaseIterable, Identifiable {
    case recovery
    case load

    var id: Self { self }

    var title: String {
        switch self {
        case .recovery: "Regeneration"
        case .load: "Belastung"
        }
    }
}

/// Zeitraum für die Belastung.
enum LoadPeriod: Int, CaseIterable, Identifiable {
    case week = 7
    case twoWeeks = 14
    case month = 30

    var id: Self { self }

    var title: String {
        switch self {
        case .week: "7 Tage"
        case .twoWeeks: "14 Tage"
        case .month: "30 Tage"
        }
    }
}

/// Einmal je Darstellung berechnete Werte der Muskelkarte.
struct MuscleSnapshot {
    let recovery: [MuscleGroup: RecoveryStatus]
    let load: [MuscleGroup: MuscleLoad]
    /// Letztes Training je Muskel innerhalb der geladenen 30 Tage.
    let lastSessions: [MuscleGroup: MuscleLastSession]

    var maximumSets: Double {
        max(load.values.map(\.sets).max() ?? 0, 1)
    }

    func status(_ muscle: MuscleGroup) -> RecoveryStatus {
        recovery[muscle] ?? .recovered
    }

    func sets(_ muscle: MuscleGroup) -> Double {
        load[muscle]?.sets ?? 0
    }
}

/// Muskelregeneration und Muskel-Heatmap (BO-03, BO-04, BO-05).
struct RecoveryView: View {
    @Query private var workouts: [Workout]
    @State private var mode: MuscleMapMode
    @State private var period: LoadPeriod = .week
    @State private var facing: BodyFacing = .front
    @State private var selectedMuscle: MuscleGroup?

    private static let modelAnchor = "bodyModel"

    init(mode: MuscleMapMode = .recovery) {
        let start = Calendar.current.date(byAdding: .day, value: -LoadPeriod.month.rawValue, to: .now) ?? .now
        _workouts = Query(GravityQueries.finishedWorkouts(since: start))
        _mode = State(initialValue: mode)
    }

    var body: some View {
        SkeletonGate(.detail, title: mode.title) {
            page
        }
    }

    @ViewBuilder private var page: some View {
        let snapshot = makeSnapshot()
        ScrollViewReader { proxy in
            DetailScreen(mode.title) {
                PillSelector(MuscleMapMode.allCases, selection: $mode) { $0.title }

                if mode == .load {
                    PillSelector(LoadPeriod.allCases, selection: $period) { $0.title }
                }

                header(snapshot)

                bodyModel(snapshot)
                    .id(Self.modelAnchor)
            } content: {
                // Liste nach Körperbereich gruppiert (Variante 9A vom 09.12.2026).
                ForEach(BodyRegion.allCases, id: \.self) { region in
                    GravityPanel(Self.title(of: region), footer: region == BodyRegion.allCases.last ? footer : nil) {
                        ForEach(sortedMuscles(in: snapshot).filter { $0.region == region }, id: \.self) { muscle in
                            Button {
                                select(muscle)
                                withAnimation(.snappy) { proxy.scrollTo(Self.modelAnchor, anchor: .top) }
                            } label: {
                                MuscleRow(muscle: muscle, mode: mode, snapshot: snapshot, isSelected: muscle == selectedMuscle)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .gravityHaptic(.selection, trigger: selectedMuscle)
    }

    // MARK: - Daten

    private func makeSnapshot() -> MuscleSnapshot {
        let start = Calendar.current.date(byAdding: .day, value: -period.rawValue, to: .now) ?? .now
        return MuscleSnapshot(
            recovery: RecoveryModel().status(stimuli: MuscleStatus.stimuli(from: workouts), now: .now),
            load: MuscleStatus.load(from: workouts.filter { $0.startedAt >= start }),
            lastSessions: MuscleStatus.lastSessions(from: workouts)
        )
    }

    /// Regeneration: am wenigsten erholt zuerst. Belastung: meiste Sätze zuerst.
    private func sortedMuscles(in snapshot: MuscleSnapshot) -> [MuscleGroup] {
        switch mode {
        case .recovery:
            MuscleGroup.allCases.sorted { snapshot.status($0).percent < snapshot.status($1).percent }
        case .load:
            MuscleGroup.allCases.sorted { snapshot.sets($0) > snapshot.sets($1) }
        }
    }

    private func color(for muscle: MuscleGroup, in snapshot: MuscleSnapshot) -> Color {
        switch mode {
        case .recovery:
            return GravityColor.bodyModelRecovery(percent: snapshot.status(muscle).percent)
        case .load:
            let sets = snapshot.sets(muscle)
            guard sets > 0 else { return GravityColor.Data.comparison }
            return LoadLegend.color(fraction: sets / snapshot.maximumSets)
        }
    }

    // MARK: - Ansicht

    /// Drehbarer 3D-Körper mit Seitenwahl und Legende; ein getippter Muskel zeigt darunter seine Details.
    private func bodyModel(_ snapshot: MuscleSnapshot) -> some View {
        VStack(spacing: GravitySpacing.large) {
            MuscleBodyView(facing: facing, selection: $selectedMuscle) { color(for: $0, in: snapshot) }
                .frame(height: 420)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .topTrailing) {
                    if selectedMuscle == nil {
                        BodyTapHint()
                            .transition(.opacity)
                    }
                }
                // Drehen-Knopf statt Vorne/Hinten-Umschalter (Variante 9A vom 09.12.2026).
                .overlay(alignment: .bottomTrailing) {
                    RoundIconButton(
                        facing == .front ? String(localized: "Rückseite zeigen") : String(localized: "Vorderseite zeigen"),
                        systemImage: "arrow.triangle.2.circlepath"
                    ) {
                        withAnimation(.snappy) { facing = facing == .front ? .back : .front }
                    }
                }

            switch mode {
            case .recovery: RecoveryLegend()
            case .load: LoadLegend()
            }

            if let muscle = selectedMuscle {
                MuscleDetailCard(muscle: muscle, mode: mode, snapshot: snapshot) {
                    selectedMuscle = nil
                }
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.snappy, value: selectedMuscle)
    }

    /// Wählt einen Muskel aus der Liste und dreht den Körper auf die Seite, auf der er liegt.
    /// Erneutes Tippen hebt die Auswahl auf.
    private func select(_ muscle: MuscleGroup) {
        selectedMuscle = muscle == selectedMuscle ? nil : muscle
        if selectedMuscle != nil {
            facing = muscle.visibleSide
        }
    }

    private static func title(of region: BodyRegion) -> String {
        switch region {
        case .upperBody: String(localized: "Oberkörper")
        case .core: String(localized: "Rumpf")
        case .lowerBody: String(localized: "Beine")
        }
    }

    private var footer: String {
        switch mode {
        case .recovery: "Am wenigsten erholte Muskeln zuerst. Muskel antippen, um zu sehen, welches Training ihn belastet hat."
        case .load: "Farbe nach gewichteten Arbeitssätzen: primäre Muskeln zählen voll, sekundäre halb."
        }
    }

    /// Großer Wert oben: wie viele Muskeln erholt sind bzw. wie viele Sätze im Zeitraum anfielen.
    @ViewBuilder
    private func header(_ snapshot: MuscleSnapshot) -> some View {
        switch mode {
        case .recovery:
            let percents = MuscleGroup.allCases.map { snapshot.status($0).percent }
            let recovered = percents.filter { RecoveryLevel(percent: $0) == .recovered }.count
            let lowest = percents.min() ?? 100
            DetailHeader(
                value: "\(recovered)",
                unit: "von \(MuscleGroup.allCases.count) erholt",
                caption: "Stand jetzt",
                rating: Self.rating(lowest),
                ratingColor: GravityColor.recovery(percent: lowest)
            )
        case .load:
            let sets = snapshot.load.values.map(\.sets).reduce(0, +)
            DetailHeader(
                value: GravityFormat.number(sets, maxFractionDigits: 0),
                unit: "Sätze",
                caption: "Letzte \(period.title)",
                rating: nil
            )
        }
    }

    private static func rating(_ lowestPercent: Double) -> String {
        switch RecoveryLevel(percent: lowestPercent) {
        case .strained: "Belastet"
        case .recovering: "Erholt sich"
        case .recovered: "Bereit"
        }
    }
}

#Preview {
    NavigationStack {
        RecoveryView()
    }
    .modelContainer(PreviewData.makeContainer())
    .gravityTheme()
}
