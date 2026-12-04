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
            weightHero
            ActionChipRow {
                ActionChip("Gewicht eintragen", systemImage: "scalemass.fill", color: GravityColor.body) {
                    newEntry = MeasurementEntry(series: .kind(.bodyWeight), value: latest(.kind(.bodyWeight))?.value)
                }
                ActionChip("Körperfett", systemImage: "drop.fill", color: GravityColor.strength) {
                    newEntry = MeasurementEntry(series: .kind(.bodyFat), value: latest(.kind(.bodyFat))?.value)
                }
                ActionChip("Eigenes Maß", systemImage: "ruler.fill", color: GravityColor.cardio) {
                    newEntry = .newCustom()
                }
            }
        } content: {
            TileGrid {
                seriesTile(.kind(.bodyFat), accent: GravityColor.strength, usesTrend: false)
                painTile
            }
            recoverySection
            measurementsSection
            if !activeNotes.isEmpty {
                GravityPanel("Aktive Schmerznotizen") {
                    ForEach(activeNotes) { note in
                        PainNoteRow(note: note)
                    }
                }
            }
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

    // MARK: - Kopfbereich

    /// Körpergewicht groß mit 7-Tage-Trend der letzten 30 Tage; Antippen öffnet den Verlauf.
    private var weightHero: some View {
        let series = MeasurementSeries.kind(.bodyWeight)
        let points = values(of: series).map { DatedValue(date: $0.date, value: $0.value) }
        let trend = BodyWeightTrend()
        let smoothed = trend.smoothed(points)
        let interval = TimeRange.month.interval()
        let shown = smoothed
            .filter { interval.contains($0.date) }
            .map { DetailChartPoint(date: $0.date, value: $0.value) }
        return NavigationLink(value: BodyRoute.series(series)) {
            VStack(alignment: .leading, spacing: GravitySpacing.small) {
                DetailHeader(
                    value: smoothed.last.map { series.format($0.value) } ?? "–",
                    caption: points.isEmpty ? String(localized: "Noch kein Gewicht eingetragen") : String(localized: "Gewicht · Trend 7 Tage"),
                    rating: trend.change(points, overDays: 30).map { String(localized: "\(series.formatChange($0)) / 30 T") },
                    ratingColor: GravityColor.body
                )
                if !shown.isEmpty {
                    DetailChart(points: shown, color: GravityColor.body, domain: interval, bucket: .day) { series.format($0) }
                        .frame(height: 150)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Kacheln

    private var painTile: some View {
        NavigationLink(value: BodyRoute.painNotes) {
            GravityTile(
                title: String(localized: "Schmerznotizen"),
                value: activeNotes.isEmpty ? String(localized: "Keine") : "\(activeNotes.count)",
                subtitle: activeNotes.isEmpty ? String(localized: "Alles in Ordnung") : String(localized: "aktiv"),
                subtitleColor: activeNotes.isEmpty ? GravityColor.positive : GravityColor.warning,
                accent: GravityColor.negative
            )
        }
        .buttonStyle(.plain)
    }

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
        return GravityPanel("Regeneration") {
            NavigationLink(value: BodyRoute.muscles(.recovery)) {
                HStack(spacing: GravitySpacing.medium) {
                    MuscleBodyView(isInteractive: false, autoRotates: true) {
                        GravityColor.recovery(percent: status[$0]?.percent ?? 100)
                    }
                    .frame(width: 90, height: 150)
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
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            NavigationLink(value: BodyRoute.muscles(.load)) {
                HStack {
                    PanelRow("Belastung pro Muskel", value: "", systemImage: "flame.fill", color: GravityColor.strength)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(GravityColor.textTertiary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Maße

    private var customSeries: [MeasurementSeries] {
        let names = Set(all.filter { $0.kind == .custom }.compactMap(\.customName).filter { !$0.isEmpty })
        return names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }.map { .custom($0) }
    }

    private var measurementsSection: some View {
        GravityPanel("Maße") {
            ForEach(MeasurementSeries.circumferences + customSeries) { series in
                NavigationLink(value: BodyRoute.series(series)) {
                    HStack {
                        Text(series.title).foregroundStyle(GravityColor.textPrimary)
                        Spacer()
                        Text(latest(series).map { series.format($0.value) } ?? "–")
                            .monospacedDigit()
                            .foregroundStyle(latest(series) == nil ? GravityColor.textTertiary : GravityColor.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(GravityColor.textTertiary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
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
