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
    @State private var isEnteringAll = false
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
            // Passen die Pillen nicht in eine Zeile (z. B. große Schrift), scrollen sie waagerecht.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: GravitySpacing.xSmall) { quickActions }
                ActionChipRow { quickActions }
            }
        } content: {
            TileGrid {
                bodyFatTile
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
        .navigationDestination(for: BodyRoute.self) { destination(for: $0) }
        .sheet(item: $newEntry) { entry in
            MeasurementEntrySheet(entry: entry) { save($0) }
        }
        .sheet(isPresented: $isEnteringAll) {
            MeasurementBatchSheet(
                series: [.kind(.bodyWeight), .kind(.bodyFat)] + MeasurementSeries.circumferences + customSeries,
                latestValue: { latest($0)?.value },
                onSave: { values, date in saveAll(values, at: date) }
            )
        }
        .errorAlert($errorMessage)
    }

    // MARK: - Kopfbereich

    /// Körpergewicht groß; alles im Kopf bezieht sich auf dieselben letzten 30 Tage:
    /// Veränderung rechts, Diagramm und Durchschnittslinie. Antippen öffnet den Verlauf.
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
                    caption: points.isEmpty ? String(localized: "Noch kein Gewicht eingetragen") : String(localized: "Gewicht · letzte 30 Tage"),
                    rating: trend.change(points, overDays: 30).map { series.formatChange($0) },
                    ratingColor: GravityColor.body
                )
                if !shown.isEmpty {
                    DetailChart(
                        points: shown,
                        color: GravityColor.body,
                        domain: interval,
                        bucket: .day,
                        averageTitle: String(localized: "Ø 30 T")
                    ) { series.format($0) }
                        .frame(height: 150)
                        .allowsHitTesting(false)
                    weightLegend
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    /// Erklärt Linie, Punkt und gepunktete Linie im Gewichtsdiagramm.
    private var weightLegend: some View {
        HStack(spacing: GravitySpacing.medium) {
            Label {
                Text("Trend (Ø 7 Tage), Punkt = heute")
            } icon: {
                Capsule().fill(GravityColor.body).frame(width: 14, height: 3)
            }
            Label {
                Text("Ø 30 Tage")
            } icon: {
                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { _ in
                        Circle().fill(GravityColor.body.opacity(0.7)).frame(width: 3, height: 3)
                    }
                }
            }
        }
        .labelStyle(LegendLabelStyle())
        .font(.caption)
        .foregroundStyle(GravityColor.textTertiary)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: .combine)
    }

    /// Einheitliche Schnellaktionen: alle in der Farbe des Körper-Bereichs, kurze Titel.
    @ViewBuilder
    private var quickActions: some View {
        ActionChip("Gewicht", systemImage: "scalemass.fill", color: GravityColor.body) {
            newEntry = MeasurementEntry(series: .kind(.bodyWeight), value: latest(.kind(.bodyWeight))?.value)
        }
        ActionChip("Körperfett", systemImage: "percent", color: GravityColor.body) {
            newEntry = MeasurementEntry(series: .kind(.bodyFat), value: latest(.kind(.bodyFat))?.value)
        }
        ActionChip("Alle Maße", systemImage: "ruler.fill", color: GravityColor.body) {
            isEnteringAll = true
        }
    }

    // MARK: - Kacheln

    private var painTile: some View {
        NavigationLink(value: BodyRoute.painNotes) {
            GravityTile(
                title: String(localized: "Schmerznotizen"),
                value: activeNotes.isEmpty ? String(localized: "Keine") : "\(activeNotes.count)",
                subtitle: activeNotes.isEmpty ? String(localized: "Keine aktiven Notizen") : String(localized: "aktiv"),
                subtitleColor: activeNotes.isEmpty ? GravityColor.textSecondary : GravityColor.warning,
                accent: activeNotes.isEmpty ? GravityColor.textSecondary : GravityColor.negative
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

    /// Körperfett: mit Wert führt die Kachel zum Verlauf, ohne Wert öffnet sie direkt die Eingabe.
    @ViewBuilder
    private var bodyFatTile: some View {
        let series = MeasurementSeries.kind(.bodyFat)
        let entries = values(of: series)
        if let last = entries.last {
            let points = entries.map { DatedValue(date: $0.date, value: $0.value) }
            let change = BodyWeightTrend().change(points, overDays: 30).map { String(localized: "\(series.formatChange($0)) / 30 T") }
            NavigationLink(value: BodyRoute.series(series)) {
                GravityTile(
                    title: series.title,
                    value: series.format(last.value),
                    subtitle: change ?? last.date.formatted(.relative(presentation: .named)),
                    accent: GravityColor.body
                ) {
                    MiniLineChart(values: points.suffix(20).map(\.value), color: GravityColor.body)
                }
            }
            .buttonStyle(.plain)
        } else {
            Button {
                newEntry = MeasurementEntry(series: series)
            } label: {
                GravityTile(
                    title: series.title,
                    value: "–",
                    subtitle: String(localized: "Noch kein Wert"),
                    accent: GravityColor.body,
                    showsDisclosure: false
                ) {
                    HStack {
                        Label("Eintragen", systemImage: "plus")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(GravityColor.body)
                            .padding(.horizontal, GravitySpacing.small)
                            .frame(minHeight: 32)
                            .background(GravityColor.body.opacity(0.16), in: .capsule)
                        Spacer(minLength: 0)
                    }
                    .frame(maxHeight: .infinity, alignment: .bottom)
                }
            }
            .buttonStyle(.plain)
            .accessibilityHint("Öffnet die Eingabe für Körperfett")
        }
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

    private func saveAll(_ values: [MeasurementSeries: Double], at date: Date) {
        do {
            for (series, value) in values {
                try measurements.add(series.kind, value: value, at: date, customName: series.customName, healthKitID: nil)
            }
            onDataChanged()
        } catch {
            errorMessage = error.localizedDescription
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

// MARK: - Maße

extension BodyView {
    private var customSeries: [MeasurementSeries] {
        let names = Set(all.filter { $0.kind == .custom }.compactMap(\.customName).filter { !$0.isEmpty })
        return names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }.map { .custom($0) }
    }

    /// Maße mit mindestens einem Wert; leere Maße stehen nur im Formular „Alle Maße eintragen“.
    private var measuredSeries: [MeasurementSeries] {
        (MeasurementSeries.circumferences + customSeries).filter { latest($0) != nil }
    }

    private var measurementsSection: some View {
        let measured = measuredSeries
        let missing = MeasurementSeries.circumferences.count - measured.filter { $0.customName == nil }.count
        let footer: String? = measured.isEmpty || missing == 0
            ? nil
            : String(localized: "\(missing) weitere Maße ohne Wert – über „Alle Maße eintragen“ ergänzen.")
        return GravityPanel("Maße", footer: footer) {
            if measured.isEmpty {
                PanelEmptyState(
                    "Noch keine Maße",
                    message: "Brust, Taille, Arme und mehr auf einmal eintragen.",
                    systemImage: "ruler",
                    tint: GravityColor.body,
                    isFramed: false,
                    buttonTitle: "Alle Maße eintragen"
                ) {
                    isEnteringAll = true
                }
            } else {
                ForEach(measured) { series in
                    NavigationLink(value: BodyRoute.series(series)) {
                        measurementRow(series)
                    }
                    .buttonStyle(.plain)
                }
                PanelAddRow(title: "Alle Maße eintragen") { isEnteringAll = true }
            }
            PanelAddRow(title: "Eigenes Maß hinzufügen") { newEntry = .newCustom() }
        }
    }

    private func measurementRow(_ series: MeasurementSeries) -> some View {
        let last = latest(series)
        return PanelItem(
            series.title,
            subtitle: last.map { $0.date.formatted(.relative(presentation: .named)) },
            systemImage: nil,
            tint: GravityColor.body
        ) {
            Text(last.map { series.format($0.value) } ?? "–")
                .monospacedDigit()
                .foregroundStyle(GravityColor.textSecondary)
            PanelChevron()
        }
    }
}

/// Legende unter Diagrammen: kleines Zeichen links, Text rechts, eng beieinander.
private struct LegendLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
            configuration.title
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
