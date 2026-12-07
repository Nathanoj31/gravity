import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Volumen je Übung als waagerechte Balken im Kopfbereich.
struct ExerciseVolumeChart: View {
    private let rows: [LabeledBar]

    init(exercises: [WorkoutExercise]) {
        let volumes = exercises.compactMap { entry -> (UUID, String, Double)? in
            let volume = WorkoutTotals(sets: entry.loggedSets).volume
            guard volume > 0 else { return nil }
            return (entry.id, entry.exercise?.name ?? String(localized: "Gelöschte Übung"), volume)
        }
        let maximum = volumes.map(\.2).max() ?? 1
        rows = volumes.map { id, name, volume in
            LabeledBar(
                id: id.uuidString,
                label: name,
                value: GravityFormat.volume(volume),
                fraction: volume / maximum,
                color: GravityColor.Data.strength
            )
        }
    }

    var body: some View {
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                Text("Volumen je Übung")
                    .font(GravityFont.metricLabel)
                    .foregroundStyle(GravityColor.textSecondary)
                LabeledBarList(rows: rows)
            }
        }
    }
}

/// Ein Balken mit Beschriftung links und Wert mit Einheit rechts.
struct LabeledBar: Identifiable {
    let id: String
    let label: String
    let value: String
    /// Anteil am größten Wert der Liste, 0…1.
    let fraction: Double
    let color: Color
}

/// Waagerechte Balken: Name und Wert stehen in einer Zeile über dem Balken, damit nichts gequetscht
/// oder abgeschnitten wird (statt Diagramm-Achsenbeschriftungen neben dem Balken).
struct LabeledBarList: View {
    let rows: [LabeledBar]

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xSmall) {
                        Text(row.label)
                            .font(.subheadline)
                            .foregroundStyle(GravityColor.textPrimary)
                            .lineLimit(2)
                        Spacer(minLength: GravitySpacing.xSmall)
                        Text(row.value)
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(GravityColor.textSecondary)
                            .fixedSize()
                    }
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(GravityColor.surfaceElevated)
                            Capsule()
                                .fill(row.color)
                                .frame(width: max(proxy.size.width * min(max(row.fraction, 0), 1), 8))
                        }
                    }
                    .frame(height: 8)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(row.label), \(row.value)")
            }
        }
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
        .panelSurface()
        .accessibilityElement(children: .combine)
    }
}

/// Gewichtete Sätze je Muskel. Eine Farbe (Kraft), weil Sätze eine Datenkategorie sind und nichts bewerten.
struct MuscleSetsPanel: View {
    let setsPerMuscle: [MuscleGroup: Double]

    var body: some View {
        let sorted = setsPerMuscle
            .filter { $0.value > 0 }
            .sorted { $0.value > $1.value }
        let maximum = sorted.first?.value ?? 1
        let rows = sorted.map { muscle, sets in
            LabeledBar(
                id: muscle.rawValue,
                label: muscle.displayName,
                value: Self.setsText(sets),
                fraction: sets / maximum,
                color: GravityColor.Data.strength
            )
        }
        GravityPanel("Muskeln", footer: "Gewichtete Sätze: Hauptmuskel 1, Hilfsmuskel 0,5.") {
            LabeledBarList(rows: rows)
                .padding(.vertical, GravitySpacing.xxSmall)
        }
    }

    /// „1 Satz“, „3 Sätze“, „1,5 Sätze“.
    static func setsText(_ sets: Double) -> String {
        sets == 1 ? String(localized: "1 Satz") : String(localized: "\(GravityFormat.number(sets, maxFractionDigits: 1)) Sätze")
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

/// Eine Übung mit Kopfzeile (Name, Volumen bzw. Distanz) und allen Sätzen in einem Panel.
///
/// Cardio hat keine Sätze: dort stehen Dauer, Distanz und Tempo nebeneinander, bei mehreren Abschnitten je Zeile.
struct ExerciseSetsPanel: View {
    let entry: WorkoutExercise

    var body: some View {
        let kind = entry.exercise?.kind ?? .weightReps
        let isCardio = kind == .cardio
        let color = isCardio ? GravityColor.Data.cardio : GravityColor.Data.strength
        GravityPanel {
            HStack(spacing: GravitySpacing.small) {
                Image(systemName: isCardio ? "figure.walk" : "dumbbell.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(color)
                    .frame(width: 32, height: 32)
                    .background(color.opacity(0.16), in: .rect(cornerRadius: GravityRadius.icon, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(GravityColor.textPrimary)
                    if let subtitle = subtitle(isCardio: isCardio) {
                        Text(subtitle)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(GravityColor.textTertiary)
                    }
                }
                Spacer(minLength: 0)
            }
            if isCardio {
                let groups = entry.setGroups
                ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                    ForEach(group.userSets) { set in
                        CardioSetRow(
                            values: set.values,
                            title: groups.count > 1 ? String(localized: "Abschnitt \(index + 1)") : nil,
                            isCompleted: set.isCompleted
                        )
                    }
                }
            } else {
                ForEach(entry.setGroups) { group in
                    VStack(spacing: GravitySpacing.xxSmall) {
                        ForEach(group.sets) { set in
                            SetSummaryRow(set: set, kind: kind)
                        }
                    }
                }
            }
        }
    }

    private func subtitle(isCardio: Bool) -> String? {
        let totals = WorkoutTotals(sets: entry.loggedSets)
        if isCardio {
            return totals.cardioMeters > 0 ? GravityFormat.distance(totals.cardioMeters) : nil
        }
        return GravityFormat.volume(totals.volume)
    }

    private var title: String {
        let name = entry.exercise?.name ?? String(localized: "Gelöschte Übung")
        guard let variant = entry.variant else { return name }
        return "\(name) · \(variant.name)"
    }
}

/// Cardio-Abschnitt: Dauer, Distanz und Tempo als kleine Kennzahlen nebeneinander.
struct CardioSetRow: View {
    let values: SetValues
    /// „Abschnitt 2“ bei mehreren Abschnitten, sonst keine Beschriftung.
    let title: String?
    let isCompleted: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            if let title {
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            HStack(alignment: .top, spacing: GravitySpacing.large) {
                if let seconds = values.durationSeconds {
                    metric("Dauer", GravityFormat.clock(seconds))
                }
                if let meters = values.distanceMeters, meters > 0 {
                    metric("Distanz", GravityFormat.distance(meters))
                }
                if let pace = CardioPace.text(seconds: values.durationSeconds, meters: values.distanceMeters) {
                    metric("Tempo", pace)
                }
                Spacer(minLength: 0)
            }
        }
        .opacity(isCompleted ? 1 : 0.5)
        .accessibilityElement(children: .combine)
    }

    private func metric(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundStyle(GravityColor.textTertiary)
            Text(value)
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(GravityColor.textPrimary)
        }
    }
}

/// Tempo als Minuten je Kilometer (bzw. Meile), z. B. „13:15 /km“.
enum CardioPace {
    static func text(seconds: Double?, meters: Double?, unit: DistanceUnit = GravityUnits.distance) -> String? {
        guard let seconds, let meters, seconds > 0, meters >= 50 else { return nil }
        let perUnit = seconds / unit.value(fromMeters: meters)
        return "\(GravityFormat.clock(perUnit)) /\(unit.symbol)"
    }
}
