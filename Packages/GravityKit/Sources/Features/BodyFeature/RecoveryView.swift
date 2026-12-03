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

/// Muskelregeneration und Muskel-Heatmap (BO-03, BO-04, BO-05).
struct RecoveryView: View {
    @Query private var workouts: [Workout]
    @State private var mode: MuscleMapMode
    @State private var period: LoadPeriod = .week

    init(mode: MuscleMapMode = .recovery) {
        let start = Calendar.current.date(byAdding: .day, value: -LoadPeriod.month.rawValue, to: .now) ?? .now
        _workouts = Query(GravityQueries.finishedWorkouts(since: start))
        _mode = State(initialValue: mode)
    }

    var body: some View {
        let snapshot = Snapshot(recovery: recovery, load: load)
        GravityScreen(mode.title) {
            Picker("Ansicht", selection: $mode) {
                ForEach(MuscleMapMode.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)

            if mode == .load {
                Picker("Zeitraum", selection: $period) {
                    ForEach(LoadPeriod.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }

            HStack(spacing: GravitySpacing.medium) {
                ForEach(MuscleMapView.Side.allCases) { side in
                    VStack(spacing: GravitySpacing.xxSmall) {
                        MuscleMapView(side: side) { color(for: $0, in: snapshot) }
                        Text(side.title)
                            .font(.caption)
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                }
            }
            .frame(height: 300)
            .frame(maxWidth: .infinity)
            .padding(GravitySpacing.medium)
            .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))

            legend

            VStack(spacing: 0) {
                let muscles = sortedMuscles(in: snapshot)
                ForEach(muscles, id: \.self) { muscle in
                    row(for: muscle, in: snapshot)
                    if muscle != muscles.last {
                        Divider().overlay(GravityColor.muted)
                    }
                }
            }
            .padding(.horizontal, GravitySpacing.medium)
            .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        }
    }

    // MARK: - Daten

    private var recovery: [MuscleGroup: RecoveryStatus] {
        RecoveryModel().status(stimuli: MuscleStatus.stimuli(from: workouts), now: .now)
    }

    private var load: [MuscleGroup: MuscleLoad] {
        let start = Calendar.current.date(byAdding: .day, value: -period.rawValue, to: .now) ?? .now
        return MuscleStatus.load(from: workouts.filter { $0.startedAt >= start })
    }

    /// Einmal je Darstellung berechnete Werte.
    private struct Snapshot {
        let recovery: [MuscleGroup: RecoveryStatus]
        let load: [MuscleGroup: MuscleLoad]

        var maximumSets: Double {
            max(load.values.map(\.sets).max() ?? 0, 1)
        }
    }

    private func sortedMuscles(in snapshot: Snapshot) -> [MuscleGroup] {
        switch mode {
        case .recovery:
            let status = snapshot.recovery
            return MuscleGroup.allCases.sorted { (status[$0]?.percent ?? 100) < (status[$1]?.percent ?? 100) }
        case .load:
            let load = snapshot.load
            return MuscleGroup.allCases.sorted { (load[$0]?.sets ?? 0) > (load[$1]?.sets ?? 0) }
        }
    }

    private func color(for muscle: MuscleGroup, in snapshot: Snapshot) -> Color {
        switch mode {
        case .recovery:
            return GravityColor.recovery(percent: snapshot.recovery[muscle]?.percent ?? 100)
        case .load:
            let sets = snapshot.load[muscle]?.sets ?? 0
            guard sets > 0 else { return GravityColor.muted }
            return GravityColor.accentDefault.opacity(0.25 + 0.75 * sets / snapshot.maximumSets)
        }
    }

    // MARK: - Ansicht

    @ViewBuilder private var legend: some View {
        switch mode {
        case .recovery:
            HStack(spacing: GravitySpacing.medium) {
                legendItem("Belastet", color: GravityColor.recovery(percent: 10))
                legendItem("Erholt sich", color: GravityColor.recovery(percent: 60))
                legendItem("Erholt", color: GravityColor.recovery(percent: 100))
            }
        case .load:
            Text("Farbe nach gewichteten Arbeitssätzen: primäre Muskeln zählen voll, sekundäre halb.")
                .font(.caption)
                .foregroundStyle(GravityColor.textSecondary)
        }
    }

    private func legendItem(_ title: String, color: Color) -> some View {
        Label {
            Text(title)
        } icon: {
            Circle().fill(color).frame(width: 10, height: 10)
        }
        .font(.caption)
        .foregroundStyle(GravityColor.textSecondary)
    }

    @ViewBuilder
    private func row(for muscle: MuscleGroup, in snapshot: Snapshot) -> some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            switch mode {
            case .recovery:
                let status = snapshot.recovery[muscle] ?? .recovered
                HStack {
                    Text(muscle.displayName).font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(Int(status.percent.rounded())) % erholt")
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.recovery(percent: status.percent))
                }
                SegmentGauge(fraction: status.percent / 100, color: GravityColor.recovery(percent: status.percent))
                if let date = status.fullyRecoveredAt {
                    Text("Voll erholt \(date.formatted(.relative(presentation: .named).locale(GravityFormat.locale)))")
                        .font(.caption)
                        .foregroundStyle(GravityColor.textSecondary)
                }
            case .load:
                let value = snapshot.load[muscle] ?? MuscleLoad()
                HStack {
                    Text(muscle.displayName).font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(GravityFormat.number(value.sets, maxFractionDigits: 1)) Sätze")
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.textSecondary)
                }
                MiniProgressBar(fraction: value.sets / snapshot.maximumSets, color: GravityColor.accentDefault)
            }
        }
        .padding(.vertical, GravitySpacing.small)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        RecoveryView()
    }
    .modelContainer(PreviewData.makeContainer())
    .gravityTheme()
}
