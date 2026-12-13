import Analytics
import DesignSystem
import Domain
import RecoveryEngine
import SwiftUI

// Bausteine der Regenerations- und Belastungsansicht (BO-03, BO-04).

extension RecoveryLevel {
    /// Kurzer Status für Legende und Detailkarte.
    var title: String {
        switch self {
        case .strained: "Belastet"
        case .recovering: "Erholt sich"
        case .recovered: "Erholt"
        }
    }
}

/// Texte rund um Erholung und letzte Belastung.
enum RecoveryText {
    /// Relativ, z. B. „gestern“, „vor 2 Tagen“ oder „in 18 Stunden“.
    static func relative(_ date: Date) -> String {
        date.formatted(.relative(presentation: .named).locale(GravityFormat.locale))
    }

    /// Prognose, z. B. „Voll erholt morgen“; `nil`, wenn der Muskel schon erholt ist.
    static func forecast(_ status: RecoveryStatus) -> String? {
        status.fullyRecoveredAt.map { "Voll erholt \(relative($0))" }
    }

    /// Letzte Belastung in einer Zeile, z. B. „Bankdrücken +1 · vor 2 Tagen“.
    static func lastLoad(_ session: MuscleLastSession?) -> String? {
        session.map { "\($0.exerciseSummary) · \(relative($0.date))" }
    }

    static func sets(_ count: Int) -> String {
        count == 1 ? "1 Satz" : "\(count) Sätze"
    }
}

// MARK: - Zeile in der Muskelliste

/// Eine Zeile der Muskelliste: oben Name und Wert, darunter der Balken, ganz unten
/// in kleiner Schrift, was den Muskel zuletzt belastet hat und wann er wieder erholt ist.
struct MuscleRow: View {
    let muscle: MuscleGroup
    let mode: MuscleMapMode
    let snapshot: MuscleSnapshot
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            HStack(alignment: .firstTextBaseline) {
                Text(muscle.displayName)
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(isSelected ? GravityColor.Action.primary : GravityColor.textPrimary)
                Spacer()
                Text(value)
                    .font(.gravity(.subheadline, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textPrimary)
            }
            MiniProgressBar(fraction: fraction, color: barColor, height: 6)
            if lastLoad != nil || forecast != nil {
                HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xSmall) {
                    if let lastLoad {
                        Text(lastLoad)
                            .foregroundStyle(GravityColor.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if let forecast {
                        Text(forecast)
                            .foregroundStyle(GravityColor.textTertiary)
                            .lineLimit(1)
                            .layoutPriority(1)
                    }
                }
                .font(.gravity(.caption))
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var value: String {
        switch mode {
        case .recovery:
            return "\(Int(snapshot.status(muscle).percent.rounded())) %"
        case .load:
            let sets = snapshot.sets(muscle)
            return "\(GravityFormat.number(sets, maxFractionDigits: 1)) \(sets == 1 ? "Satz" : "Sätze")"
        }
    }

    private var fraction: Double {
        switch mode {
        case .recovery: snapshot.status(muscle).percent / 100
        case .load: snapshot.sets(muscle) / snapshot.maximumSets
        }
    }

    private var barColor: Color {
        switch mode {
        case .recovery: GravityColor.recovery(percent: snapshot.status(muscle).percent)
        case .load: LoadLegend.color(fraction: 1)
        }
    }

    private var lastLoad: String? {
        RecoveryText.lastLoad(snapshot.lastSessions[muscle])
    }

    private var forecast: String? {
        mode == .recovery ? RecoveryText.forecast(snapshot.status(muscle)) : nil
    }
}

// MARK: - Detailkarte

/// Details zum ausgewählten Muskel unter dem Körper: Stand, Prognose und das letzte Training
/// mit den Übungen, die ihn belastet haben.
struct MuscleDetailCard: View {
    let muscle: MuscleGroup
    let mode: MuscleMapMode
    let snapshot: MuscleSnapshot
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack(alignment: .firstTextBaseline) {
                Text(muscle.displayName)
                    .font(.gravity(.headline))
                Spacer()
                Button("Schließen", systemImage: "xmark", action: onClose)
                    .labelStyle(.iconOnly)
                    .font(.gravity(.footnote, weight: .semibold))
                    .foregroundStyle(GravityColor.textSecondary)
                    .frame(width: 28, height: 28)
                    .outlineBackground(.circle)
                    .buttonStyle(.plain)
            }

            summary

            Rectangle()
                .fill(GravityColor.hairline)
                .frame(height: 1)

            lastSession
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelSurface()
    }

    @ViewBuilder private var summary: some View {
        switch mode {
        case .recovery:
            let status = snapshot.status(muscle)
            let level = RecoveryLevel(percent: status.percent)
            HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xSmall) {
                Text("\(Int(status.percent.rounded())) %")
                    .font(.gravity(.title2, weight: .bold))
                    .monospacedDigit()
                Text(level.title)
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.recovery(percent: status.percent))
                Spacer()
                if let forecast = RecoveryText.forecast(status) {
                    Text(forecast)
                        .font(.gravity(.caption))
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
            MiniProgressBar(fraction: status.percent / 100, color: GravityColor.recovery(percent: status.percent), height: 6)
        case .load:
            HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xSmall) {
                Text(GravityFormat.number(snapshot.sets(muscle), maxFractionDigits: 1))
                    .font(.gravity(.title2, weight: .bold))
                    .monospacedDigit()
                Text("gewichtete Sätze")
                    .font(.gravity(.subheadline))
                    .foregroundStyle(GravityColor.textSecondary)
            }
        }
    }

    @ViewBuilder private var lastSession: some View {
        if let session = snapshot.lastSessions[muscle] {
            VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                Text("Zuletzt belastet")
                    .font(.gravity(.caption, weight: .semibold))
                    .foregroundStyle(GravityColor.textTertiary)
                HStack(alignment: .firstTextBaseline) {
                    Text(session.workoutTitle)
                        .font(.gravity(.subheadline, weight: .semibold))
                        .lineLimit(1)
                    Spacer()
                    Text("\(GravityFormat.day(session.date)), \(GravityFormat.time(session.date))")
                        .font(.gravity(.caption))
                        .foregroundStyle(GravityColor.textSecondary)
                }
                ForEach(Array(session.exercises.enumerated()), id: \.offset) { _, exercise in
                    HStack(alignment: .firstTextBaseline) {
                        Text(exercise.name)
                            .lineLimit(1)
                        if exercise.role == .secondary {
                            Text("unterstützend")
                                .foregroundStyle(GravityColor.textTertiary)
                        }
                        Spacer()
                        Text(RecoveryText.sets(exercise.sets))
                            .monospacedDigit()
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                    .font(.gravity(.footnote))
                }
            }
        } else {
            Text("In den letzten 30 Tagen nicht trainiert.")
                .font(.gravity(.footnote))
                .foregroundStyle(GravityColor.textSecondary)
        }
    }
}

// MARK: - Legenden und Hinweis

/// Farblegende der Regeneration.
struct RecoveryLegend: View {
    var body: some View {
        HStack(spacing: GravitySpacing.medium) {
            item(.strained, percent: 10)
            item(.recovering, percent: 60)
            item(.recovered, percent: 100)
        }
        .font(.gravity(.caption))
        .foregroundStyle(GravityColor.textSecondary)
    }

    private func item(_ level: RecoveryLevel, percent: Double) -> some View {
        Label {
            Text(level.title)
        } icon: {
            Circle().fill(GravityColor.bodyModelRecovery(percent: percent)).frame(width: 8, height: 8)
        }
    }
}

/// Legende der Belastung: von wenigen zu vielen Sätzen.
struct LoadLegend: View {
    /// Farbe für einen Anteil an den meisten Sätzen eines Muskels (0…1). Ruhiges Orange von vor der
    /// Neon-Palette, damit der 3D-Körper seine Farben behält (Wahl 12A vom 13.12.2026).
    static func color(fraction: Double) -> Color {
        Color(hex: 0xEA794D).opacity(0.25 + 0.75 * min(max(fraction, 0), 1))
    }

    var body: some View {
        HStack(spacing: GravitySpacing.xSmall) {
            Text("Wenig")
            Capsule()
                .fill(.linearGradient(
                    colors: [Self.color(fraction: 0), Self.color(fraction: 1)],
                    startPoint: .leading,
                    endPoint: .trailing
                ))
                .frame(width: 96, height: 6)
            Text("Viele Sätze")
        }
        .font(.gravity(.caption))
        .foregroundStyle(GravityColor.textSecondary)
        .accessibilityElement(children: .combine)
    }
}

/// Zeigt, dass sich Muskeln antippen und heranzoomen lassen, solange keiner ausgewählt ist.
struct BodyTapHint: View {
    var body: some View {
        Label("Antippen · mit 2 Fingern zoomen", systemImage: "hand.tap.fill")
            .font(.gravity(.caption, weight: .semibold))
            .foregroundStyle(GravityColor.textSecondary)
            .padding(.horizontal, GravitySpacing.small)
            .padding(.vertical, 6)
            .outlineBackground(.capsule)
            .accessibilityHidden(true)
    }
}
