import Charts
import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Volumen je Übung als waagerechte Balken im Kopfbereich.
struct ExerciseVolumeChart: View {
    private let rows: [Row]

    init(exercises: [WorkoutExercise]) {
        rows = exercises.compactMap { entry in
            let volume = WorkoutTotals(sets: entry.loggedSets).volume
            guard volume > 0 else { return nil }
            return Row(id: entry.id, name: entry.exercise?.name ?? String(localized: "Gelöschte Übung"), volume: volume)
        }
    }

    var body: some View {
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                Text("Volumen je Übung")
                    .font(GravityFont.metricLabel)
                    .foregroundStyle(GravityColor.textSecondary)
                Chart(rows) { row in
                    BarMark(x: .value("Volumen", row.volume), y: .value("Übung", row.name))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [GravityColor.strength.opacity(0.55), GravityColor.strength],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(5)
                        .annotation(position: .trailing, spacing: 6) {
                            Text(GravityFormat.volume(row.volume))
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(GravityColor.textSecondary)
                        }
                }
                .chartXAxis(.hidden)
                .chartYAxis {
                    AxisMarks { _ in
                        AxisValueLabel()
                            .foregroundStyle(GravityColor.textPrimary)
                    }
                }
                .chartXScale(range: .plotDimension(endPadding: 70))
                .frame(height: CGFloat(rows.count) * 34 + 8)
            }
        }
    }

    private struct Row: Identifiable {
        let id: UUID
        let name: String
        let volume: Double
    }
}

/// Farben des Session-Scores: ab 80 grün, ab 60 gelb-orange, darunter orange-rot.
enum SessionScoreStyle {
    static func color(for score: Int) -> Color {
        switch score {
        case 80...: GravityColor.positive
        case 60..<80: GravityColor.highlight
        default: GravityColor.negative
        }
    }

    static func rating(for score: Int) -> String {
        switch score {
        case 80...: String(localized: "Starke Einheit")
        case 60..<80: String(localized: "Solide Einheit")
        default: String(localized: "Lockere Einheit")
        }
    }
}

/// Session-Score als Ring mit Einordnung und Bestleistungen.
struct SessionScorePanel: View {
    let score: Int
    let records: Int

    var body: some View {
        let color = SessionScoreStyle.color(for: score)
        HStack(spacing: GravitySpacing.medium) {
            ZStack {
                Circle().stroke(color.opacity(0.18), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: CGFloat(min(max(score, 0), 100)) / 100)
                    .stroke(color, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(score)")
                    .font(GravityFont.metricValue)
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textPrimary)
            }
            .frame(width: 76, height: 76)

            VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
                Text("Session-Score")
                    .font(GravityFont.metricLabel)
                    .foregroundStyle(GravityColor.textSecondary)
                Text(SessionScoreStyle.rating(for: score))
                    .font(.title3.bold())
                    .foregroundStyle(color)
                if records > 0 {
                    Label(
                        records == 1 ? String(localized: "1 neue Bestleistung") : String(localized: "\(records) neue Bestleistungen"),
                        systemImage: "trophy.fill"
                    )
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GravityColor.highlight)
                } else {
                    Text("Aus Volumen, Plan, Rekorden und Regelmäßigkeit.")
                        .font(.footnote)
                        .foregroundStyle(GravityColor.textTertiary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(GravitySpacing.medium)
        .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Gewichtete Sätze je Muskel, eingefärbt nach Körperregion.
struct MuscleSetsPanel: View {
    let setsPerMuscle: [MuscleGroup: Double]

    var body: some View {
        let rows = setsPerMuscle
            .filter { $0.value > 0 }
            .sorted { $0.value > $1.value }
        GravityPanel("Muskeln", footer: "Gewichtete Sätze: Hauptmuskel 1, Hilfsmuskel 0,5.") {
            Chart(rows, id: \.key) { row in
                BarMark(x: .value("Sätze", row.value), y: .value("Muskel", row.key.displayName))
                    .foregroundStyle(Self.color(for: row.key.region))
                    .cornerRadius(4)
                    .annotation(position: .trailing, spacing: 6) {
                        Text(GravityFormat.number(row.value, maxFractionDigits: 1))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(GravityColor.textSecondary)
                    }
            }
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks { _ in
                    AxisValueLabel().foregroundStyle(GravityColor.textPrimary)
                }
            }
            .chartXScale(range: .plotDimension(endPadding: 36))
            .frame(height: CGFloat(rows.count) * 28 + 8)
            .padding(.vertical, GravitySpacing.xxSmall)
        }
    }

    static func color(for region: BodyRegion) -> Color {
        switch region {
        case .upperBody: GravityColor.strength
        case .core: GravityColor.highlight
        case .lowerBody: GravityColor.body
        }
    }
}

/// Werte aus Apple Health während des Trainings (DA-03).
struct HealthMetricsPanel: View {
    let metrics: WorkoutHealthMetrics

    var body: some View {
        GravityPanel("Apple Health") {
            if let average = metrics.averageHeartRate {
                PanelRow("Ø Herzfrequenz", value: "\(Int(average.rounded())) bpm", systemImage: "heart.fill", color: .pink)
            }
            if let maximum = metrics.maximumHeartRate {
                PanelRow("Max. Herzfrequenz", value: "\(Int(maximum.rounded())) bpm", systemImage: "bolt.heart.fill", color: GravityColor.negative)
            }
            if let energy = metrics.activeEnergy {
                PanelRow("Aktive Energie", value: "\(Int(energy.rounded())) kcal", systemImage: "flame.fill", color: GravityColor.strength)
            }
        }
    }
}

/// Eine Übung mit Kopfzeile (Name, Volumen) und allen Sätzen in einem Panel.
struct ExerciseSetsPanel: View {
    let entry: WorkoutExercise

    var body: some View {
        let kind = entry.exercise?.kind ?? .weightReps
        let volume = WorkoutTotals(sets: entry.loggedSets).volume
        GravityPanel {
            HStack(spacing: GravitySpacing.small) {
                Image(systemName: kind == .cardio ? "figure.run" : "dumbbell.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(kind == .cardio ? GravityColor.cardio : GravityColor.strength)
                    .frame(width: 32, height: 32)
                    .background(
                        (kind == .cardio ? GravityColor.cardio : GravityColor.strength).opacity(0.16),
                        in: .rect(cornerRadius: GravityRadius.icon, style: .continuous)
                    )
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(GravityColor.textPrimary)
                    if volume > 0 {
                        Text(GravityFormat.volume(volume))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(GravityColor.textTertiary)
                    }
                }
                Spacer(minLength: 0)
            }
            ForEach(entry.setGroups) { group in
                VStack(spacing: GravitySpacing.xxSmall) {
                    ForEach(group.sets) { set in
                        SetSummaryRow(set: set, kind: kind)
                    }
                }
            }
        }
    }

    private var title: String {
        let name = entry.exercise?.name ?? String(localized: "Gelöschte Übung")
        guard let variant = entry.variant else { return name }
        return "\(name) · \(variant.name)"
    }
}
