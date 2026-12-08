import Analytics
import DesignSystem
import Domain
import InsightsEngine
import Persistence
import SwiftData
import SwiftUI

/// Aktionen aus der Detailansicht, die andere Bereiche betreffen.
public enum WorkoutDetailAction {
    case edit(Workout)
    /// Gleiche Übungen und Sätze noch einmal trainieren (PL-04).
    case repeatWorkout(Workout)
    /// Als Vorlage speichern (PL-04).
    case saveTemplate(Workout, name: String)
}

/// Ein vergangenes Training: Kopf mit Volumen und Score, Vergleich zum letzten passenden Training,
/// Diagramme zu Übungen und Muskeln, Apple-Health-Werte und alle Sätze.
/// Bearbeiten, wiederholen, als Vorlage sichern oder löschen (WO-21, PL-04).
public struct WorkoutDetailView: View {
    private let workout: Workout
    private let repository: any WorkoutRepository
    private let onAction: @MainActor (WorkoutDetailAction) -> Void
    private let loadHealthMetrics: @MainActor (Workout) async -> WorkoutHealthMetrics?

    @Environment(\.dismiss) private var dismiss
    @Query(GravityQueries.finishedWorkouts) private var allWorkouts: [Workout]
    @AppStorage(AnalyticsSettings.weeklyTargetKey) private var weeklyTarget = AnalyticsSettings.defaultWeeklyTarget
    @State private var healthMetrics: WorkoutHealthMetrics?
    @State private var isConfirmingDelete = false
    @State private var isNamingTemplate = false
    @State private var templateName = ""

    /// - Parameter loadHealthMetrics: Herzfrequenz und Energie aus Apple Health (DA-03); `nil` ohne Abgleich.
    public init(
        workout: Workout,
        repository: any WorkoutRepository,
        loadHealthMetrics: @escaping @MainActor (Workout) async -> WorkoutHealthMetrics? = { _ in nil },
        onAction: @escaping @MainActor (WorkoutDetailAction) -> Void
    ) {
        self.workout = workout
        self.repository = repository
        self.loadHealthMetrics = loadHealthMetrics
        self.onAction = onAction
    }

    public var body: some View {
        SkeletonGate(.detail, title: workout.displayTitle) {
            page
        }
    }

    @ViewBuilder private var page: some View {
        let analytics = WorkoutAnalytics.cached(allWorkouts)
        let digest = analytics.digest(for: workout.id)
        let previous = digest?.previousComparable(in: analytics.digests)
        let score = analytics.sessionScore(for: workout.id, weeklyTarget: weeklyTarget)

        DetailScreen(workout.displayTitle) {
            WorkoutDetailHeader(workout: workout, score: score)
            ExerciseVolumeChart(exercises: workout.orderedExercises)
        } content: {
            WorkoutStatsGrid(workout: workout, digest: digest, previous: previous)
            if workout.isShortSession {
                GravityPanel {
                    PanelNote(
                        text: String(localized: "Kurzeinheit unter 5 Minuten, wahrscheinlich ein Test. Dafür gibt es keinen Session-Score."),
                        systemImage: "info.circle"
                    )
                }
            }
            if let notes = workout.notes?.trimmingCharacters(in: .whitespacesAndNewlines), !notes.isEmpty {
                // Notiz des Trainings, z. B. Ergebnisse von EMOM/AMRAP-Timern (CA-10).
                GravityPanel(String(localized: "Notiz")) {
                    PanelNote(text: notes, systemImage: "note.text")
                }
            }
            if let score, !workout.isShortSession {
                SessionScorePanel(score: score, records: digest?.personalRecords ?? 0)
            }
            if let digest, !digest.setsPerMuscle.isEmpty {
                MuscleSetsPanel(setsPerMuscle: digest.setsPerMuscle)
            }
            if let healthMetrics {
                HealthMetricsPanel(metrics: healthMetrics)
            }
            ForEach(workout.orderedExercises) { entry in
                ExerciseSetsPanel(entry: entry)
            }
        }
        .task(id: workout.id) { healthMetrics = await loadHealthMetrics(workout) }
        .toolbar { toolbar }
        .alert("Als Vorlage sichern", isPresented: $isNamingTemplate) {
            TextField("Name", text: $templateName)
            Button("Abbrechen", role: .cancel) {}
            Button("Sichern") { onAction(.saveTemplate(workout, name: templateName)) }
        } message: {
            Text("Übungen, Geräte, Satztypen und Supersätze werden übernommen.")
        }
        .confirmationDialog("Training löschen?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                dismiss()
                Task {
                    try? await Task.sleep(for: .milliseconds(400))
                    try? repository.delete(workout)
                }
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ScreenActionToolbarItem("Bearbeiten", systemImage: "pencil") { onAction(.edit(workout)) }
        MoreMenuToolbarItem {
            Button("Wiederholen", systemImage: "arrow.clockwise") { onAction(.repeatWorkout(workout)) }
            Button("Als Vorlage sichern", systemImage: "square.and.arrow.down") {
                templateName = workout.displayTitle
                isNamingTemplate = true
            }
            Button("Löschen", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
        }
    }
}

/// Kopf: Volumen groß (Cardio: Dauer), Datum, Uhrzeit und Spind, Score als farbige Einordnung.
private struct WorkoutDetailHeader: View {
    let workout: Workout
    let score: Int?

    var body: some View {
        let totals = workout.totals
        let unit = GravityUnits.weight
        if totals.volume > 0 && !workout.isCardioSession {
            DetailHeader(
                value: GravityFormat.number((totals.volume * unit.perKilogram).rounded(), maxFractionDigits: 0),
                unit: String(localized: "\(unit.symbol) Volumen"),
                caption: caption,
                rating: score.map { String(localized: "Score \($0)") },
                ratingColor: SessionScoreStyle.color(for: score ?? 0)
            )
        } else {
            DetailHeader(
                value: GravityFormat.duration(workout.duration()),
                caption: caption,
                rating: workout.isCardioSession ? nil : score.map { String(localized: "Score \($0)") },
                ratingColor: SessionScoreStyle.color(for: score ?? 0)
            )
        }
    }

    /// Datum und Uhrzeit; die Spindnummer ist eine Notiz, keine Kennzahl, und steht deshalb hier statt im Raster.
    private var caption: String {
        var parts = [GravityFormat.day(workout.startedAt), GravityFormat.time(workout.startedAt)]
        if let locker = workout.lockerNumber {
            parts.append(String(localized: "Spind \(locker)"))
        }
        return parts.joined(separator: " · ")
    }
}

/// Kennzahlen mit Vergleich zum letzten passenden Training.
private struct WorkoutStatsGrid: View {
    let workout: Workout
    let digest: WorkoutDigest?
    let previous: WorkoutDigest?

    var body: some View {
        let totals = workout.totals
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            StatGrid(items(totals: totals), accent: workout.isCardioSession ? GravityColor.Data.cardio : GravityColor.Data.strength)
            if let previous, !workout.isCardioSession {
                Text("Verglichen mit dem Training vom \(GravityFormat.day(previous.startedAt)).")
                    .font(.footnote)
                    .foregroundStyle(GravityColor.textTertiary)
                    .padding(.horizontal, GravitySpacing.xxSmall)
            }
        }
    }

    private func items(totals: WorkoutTotals) -> [StatItem] {
        workout.isCardioSession ? cardioItems(totals: totals) : strengthItems(totals: totals)
    }

    /// Kraft: Dauer, Arbeitssätze, Volumen; Bestleistungen nur, wenn es welche gab; Cardio-Anteil, falls vorhanden.
    private func strengthItems(totals: WorkoutTotals) -> [StatItem] {
        let duration = workout.duration()
        var items = [
            StatItem(
                "Dauer",
                value: GravityFormat.duration(duration),
                trend: previous.flatMap { MetricTrend(current: duration, previous: $0.duration, higherIsBetter: nil) }
            ),
            StatItem(
                "Arbeitssätze",
                value: "\(totals.workingSets)",
                trend: previous.flatMap { MetricTrend(current: Double(totals.workingSets), previous: Double($0.workingSets)) }
            ),
            StatItem(
                "Volumen",
                value: GravityFormat.volume(totals.volume),
                trend: previous.flatMap { MetricTrend(current: totals.volume, previous: $0.volume) }
            ),
        ]
        if let records = digest?.personalRecords, records > 0 {
            items.append(StatItem("Bestleistungen", value: "\(records)", detail: String(localized: "Neue Rekorde")))
        }
        if let rest = workout.restStatistics {
            items.append(StatItem(
                "Ø Pause",
                value: GravityFormat.clock(rest.averageSeconds),
                detail: String(localized: "Längste \(GravityFormat.clock(rest.longestSeconds))")
            ))
        }
        if totals.cardioSeconds > 0 {
            items.append(StatItem("Cardio", value: GravityFormat.duration(totals.cardioSeconds)))
        }
        if totals.cardioMeters > 0 {
            items.append(StatItem("Distanz", value: GravityFormat.distance(totals.cardioMeters)))
        }
        return items
    }

    /// Cardio (z. B. Gehen): Dauer, Distanz und Tempo statt Sätzen und Volumen.
    private func cardioItems(totals: WorkoutTotals) -> [StatItem] {
        let active = totals.cardioSeconds > 0 ? totals.cardioSeconds : workout.duration()
        var items = [StatItem("Dauer", value: GravityFormat.duration(active))]
        if totals.cardioMeters > 0 {
            items.append(StatItem("Distanz", value: GravityFormat.distance(totals.cardioMeters)))
        }
        if let pace = CardioPace.text(seconds: active, meters: totals.cardioMeters) {
            items.append(StatItem("Ø Tempo", value: pace))
        }
        let elapsed = workout.duration()
        if elapsed - active >= 60 {
            items.append(StatItem("Gesamtzeit", value: GravityFormat.duration(elapsed)))
        }
        return items
    }
}

/// Ein Satz in der Detailansicht.
struct SetSummaryRow: View {
    let set: SetEntry
    let kind: ExerciseKind

    var body: some View {
        HStack {
            Text(label)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(set.type == .working ? GravityColor.textSecondary : GravityColor.warning)
                .frame(width: 90, alignment: .leading)
            Text(SetValuesFormat.describe(set.values, kind: kind))
                .monospacedDigit()
                .foregroundStyle(GravityColor.textPrimary)
            // Griff, Band, Weste, Kipping (CA-04, CA-06 bis CA-08).
            let technique = SetTechniqueFormat.describe(set.technique)
            if !technique.isEmpty {
                Text(technique)
                    .font(.caption)
                    .foregroundStyle(GravityColor.textTertiary)
                    .lineLimit(1)
            }
            Spacer()
            if !set.isCompleted {
                Text("offen")
                    .font(.caption)
                    .foregroundStyle(GravityColor.textTertiary)
            }
        }
    }

    private var label: String {
        let side = set.side == .both ? "" : " \(set.side.displayName)"
        return set.type == .working ? String(localized: "Satz\(side)") : "\(set.type.displayName)\(side)"
    }
}
