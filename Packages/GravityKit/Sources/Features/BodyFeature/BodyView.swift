import Analytics
import DesignSystem
import Domain
import InsightsEngine
import Persistence
import RecoveryEngine
import SwiftData
import SwiftUI

/// Ziele innerhalb des Körper-Tabs.
enum BodyRoute: Hashable {
    case series(MeasurementSeries)
    case muscles(MuscleMapMode)
    case painNotes
}

/// Körper-Tab: Gewicht, Maße, Regeneration und Schmerznotizen (requirements.md, Abschnitt 2.2; BO-01 bis BO-06).
public struct BodyView: View {
    private let measurements: any BodyMeasurementRepository
    private let painNotes: any PainNoteRepository
    private let onDataChanged: @MainActor () -> Void

    @Query(GravityQueries.bodyMeasurements) private var all: [BodyMeasurement]
    @Query(GravityQueries.activePainNotes) private var activeNotes: [PainNote]
    @Query private var recentWorkouts: [Workout]
    @State private var newEntry: MeasurementEntry?
    @State private var errorMessage: String?

    /// - Parameter onDataChanged: Nach jedem neuen Messwert, z. B. für den Abgleich mit Apple Health.
    public init(
        measurements: any BodyMeasurementRepository,
        painNotes: any PainNoteRepository,
        onDataChanged: @escaping @MainActor () -> Void = {}
    ) {
        self.measurements = measurements
        self.painNotes = painNotes
        self.onDataChanged = onDataChanged
        let start = Calendar.current.date(byAdding: .day, value: -14, to: .now) ?? .now
        _recentWorkouts = Query(GravityQueries.finishedWorkouts(since: start))
    }

    public var body: some View {
        GravityScreen("Körper") {
            TileGrid {
                seriesTile(.kind(.bodyWeight), accent: GravityColor.body, usesTrend: true)
                seriesTile(.kind(.bodyFat), accent: GravityColor.strength, usesTrend: false)
            }
            recoverySection
            measurementsSection
            painSection
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Gewicht eintragen", systemImage: "scalemass") {
                    newEntry = MeasurementEntry(series: .kind(.bodyWeight), value: latest(.kind(.bodyWeight))?.value)
                }
            }
        }
        .navigationDestination(for: BodyRoute.self) { destination(for: $0) }
        .sheet(item: $newEntry) { entry in
            MeasurementEntrySheet(entry: entry) { save($0) }
        }
        .errorAlert($errorMessage)
    }

    // MARK: - Kacheln

    private func values(of series: MeasurementSeries) -> [BodyMeasurement] {
        all.filter { series.contains($0) }
    }

    private func latest(_ series: MeasurementSeries) -> BodyMeasurement? {
        values(of: series).last
    }

    private func seriesTile(_ series: MeasurementSeries, accent: Color, usesTrend: Bool) -> some View {
        let entries = values(of: series)
        let points = entries.map { DatedValue(date: $0.date, value: $0.value) }
        let trend = BodyWeightTrend()
        let shown = usesTrend ? trend.smoothed(points) : points
        let change = trend.change(points, overDays: 30).map { "\(series.formatChange($0)) in 30 Tagen" }
        let subtitle: String? = entries.isEmpty ? "Noch kein Wert" : change
        return NavigationLink(value: BodyRoute.series(series)) {
            GravityTile(
                title: series.title,
                value: shown.last.map { series.format($0.value) } ?? "–",
                subtitle: subtitle,
                accent: accent
            ) {
                MiniLineChart(values: shown.suffix(20).map(\.value), color: accent)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Regeneration

    private var recoverySection: some View {
        let status = RecoveryModel().status(stimuli: MuscleStatus.stimuli(from: recentWorkouts), now: .now)
        let mostStrained = MuscleGroup.allCases
            .filter { (status[$0]?.percent ?? 100) < 100 }
            .sorted { (status[$0]?.percent ?? 100) < (status[$1]?.percent ?? 100) }
            .prefix(3)
        return VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader("Regeneration")
            NavigationLink(value: BodyRoute.muscles(.recovery)) {
                HStack(spacing: GravitySpacing.medium) {
                    HStack(spacing: GravitySpacing.xSmall) {
                        ForEach(MuscleMapView.Side.allCases) { side in
                            MuscleMapView(side: side) { GravityColor.recovery(percent: status[$0]?.percent ?? 100) }
                        }
                    }
                    .frame(width: 110, height: 120)
                    VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                        if mostStrained.isEmpty {
                            Text("Alle Muskeln erholt")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(GravityColor.recovery)
                        }
                        ForEach(Array(mostStrained), id: \.self) { muscle in
                            let percent = status[muscle]?.percent ?? 100
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(muscle.displayName).font(.caption.weight(.semibold))
                                    Spacer()
                                    Text("\(Int(percent.rounded())) %")
                                        .font(.caption)
                                        .monospacedDigit()
                                        .foregroundStyle(GravityColor.recovery(percent: percent))
                                }
                                SegmentGauge(fraction: percent / 100, color: GravityColor.recovery(percent: percent))
                            }
                        }
                    }
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(GravityColor.textTertiary)
                }
                .padding(GravitySpacing.medium)
                .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
            }
            .buttonStyle(.plain)
            NavigationLink(value: BodyRoute.muscles(.load)) {
                Label("Belastung pro Muskel", systemImage: "flame")
                    .font(.subheadline.weight(.medium))
            }
        }
    }

    // MARK: - Maße

    private var customSeries: [MeasurementSeries] {
        let names = Set(all.filter { $0.kind == .custom }.compactMap(\.customName).filter { !$0.isEmpty })
        return names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }.map { .custom($0) }
    }

    private var measurementsSection: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader("Maße", actionTitle: "Eigenes Maß") {
                newEntry = .newCustom()
            }
            VStack(spacing: 0) {
                let rows = MeasurementSeries.circumferences + customSeries
                ForEach(rows) { series in
                    NavigationLink(value: BodyRoute.series(series)) {
                        HStack {
                            Text(series.title).foregroundStyle(GravityColor.textPrimary)
                            Spacer()
                            Text(latest(series).map { series.format($0.value) } ?? "–")
                                .monospacedDigit()
                                .foregroundStyle(GravityColor.textSecondary)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(GravityColor.textTertiary)
                        }
                        .padding(.vertical, GravitySpacing.small)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    if series != rows.last {
                        Divider().overlay(GravityColor.muted)
                    }
                }
            }
            .padding(.horizontal, GravitySpacing.medium)
            .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        }
    }

    // MARK: - Schmerznotizen

    private var painSection: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            NavigationLink(value: BodyRoute.painNotes) {
                HStack {
                    Text("Schmerznotizen")
                        .font(GravityFont.sectionTitle)
                        .foregroundStyle(GravityColor.textPrimary)
                    Spacer()
                    Text(activeNotes.isEmpty ? "Keine aktiv" : "\(activeNotes.count) aktiv")
                        .font(.subheadline)
                        .foregroundStyle(GravityColor.textSecondary)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(GravityColor.textTertiary)
                }
            }
            .buttonStyle(.plain)
            ForEach(activeNotes) { note in
                PainNoteRow(note: note)
            }
        }
    }

    // MARK: - Navigation und Aktionen

    @ViewBuilder
    private func destination(for route: BodyRoute) -> some View {
        switch route {
        case .series(let series):
            MeasurementHistoryView(series: series, repository: measurements, onChange: onDataChanged)
        case .muscles(let mode):
            RecoveryView(mode: mode)
        case .painNotes:
            PainNotesView(repository: painNotes)
        }
    }

    private func save(_ entry: MeasurementEntry) {
        guard let series = entry.series, let value = entry.value else { return }
        do {
            try measurements.add(series.kind, value: value, at: entry.date, customName: series.customName, healthKitID: nil)
            onDataChanged()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    NavigationStack {
        BodyView(
            measurements: SwiftDataBodyMeasurementRepository(context: container.mainContext),
            painNotes: SwiftDataPainNoteRepository(context: container.mainContext)
        )
    }
    .modelContainer(container)
    .gravityTheme()
}
