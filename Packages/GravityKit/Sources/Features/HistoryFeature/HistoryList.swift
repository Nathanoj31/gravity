import DesignSystem
import Domain
import InsightsEngine
import Persistence
import SwiftUI

/// Trainings eines Tages: Tagesüberschrift, darunter die Einheiten in einem Panel.
struct HistoryDay: Identifiable {
    let day: Date
    let workouts: [Workout]

    var id: Date { day }

    /// Teilt Trainings (neueste zuerst) in Tage auf, die Reihenfolge bleibt erhalten.
    static func group(_ workouts: [Workout], calendar: Calendar = .gravity) -> [HistoryDay] {
        var days: [HistoryDay] = []
        for workout in workouts {
            let day = calendar.startOfDay(for: workout.startedAt)
            if let last = days.last, last.day == day {
                days[days.count - 1] = HistoryDay(day: day, workouts: last.workouts + [workout])
            } else {
                days.append(HistoryDay(day: day, workouts: [workout]))
            }
        }
        return days
    }
}

/// Ein Tag im Verlauf: Datum als Überschrift (einmal, nicht je Training), darunter die Einheiten mit Uhrzeit.
struct HistoryDaySection: View {
    let day: HistoryDay

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            HStack(alignment: .firstTextBaseline) {
                Text(day.day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(GravityFormat.locale)))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GravityColor.textSecondary)
                Spacer(minLength: GravitySpacing.xSmall)
                if day.workouts.count > 1 {
                    Text("\(day.workouts.count) Einheiten")
                        .font(.footnote)
                        .foregroundStyle(GravityColor.textTertiary)
                }
            }
            .padding(.horizontal, GravitySpacing.xxSmall)
            .accessibilityAddTraits(.isHeader)

            GravityPanel {
                ForEach(day.workouts) { workout in
                    NavigationLink(value: HistoryRoute.workout(workout.id)) {
                        HStack(spacing: GravitySpacing.small) {
                            WorkoutBadge(workout: workout)
                            WorkoutRow(workout: workout)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(GravityColor.textTertiary)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// Symbol links in einer Trainingszeile: Kraft orange, Cardio türkis. Das Datum steht in der Tagesüberschrift.
struct WorkoutBadge: View {
    let workout: Workout

    var body: some View {
        let isCardio = workout.isCardioSession
        let color = isCardio ? GravityColor.Data.cardio : GravityColor.Data.strength
        Image(systemName: isCardio ? "figure.walk" : "dumbbell.fill")
            .font(.subheadline.weight(.bold))
            .foregroundStyle(color)
            .frame(width: 38, height: 38)
            .background(color.opacity(0.15), in: .rect(cornerRadius: GravityRadius.icon, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Zeile mit Titel, Kennzeichen und Kennzahlen.
///
/// Kennzahlen sind je Art immer gleich aufgebaut: Kraft „Uhrzeit · Dauer · Sätze · Volumen“ (auch 0 kg),
/// Cardio „Uhrzeit · Dauer · Distanz“. Abgebrochene Trainings sind abgeblendet, Kurzeinheiten markiert.
struct WorkoutRow: View {
    let workout: Workout

    var body: some View {
        let isEmpty = workout.isEmptySession
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: GravitySpacing.xSmall) {
                Text(workout.displayTitle)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(2)
                if let tag {
                    WorkoutTag(title: tag)
                }
            }
            Text(isEmpty ? String(localized: "\(GravityFormat.time(workout.startedAt)) · kein Satz abgehakt") : WorkoutRowText.details(for: workout))
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(GravityColor.textSecondary)
        }
        .padding(.vertical, 2)
        .opacity(isEmpty || workout.isShortSession ? 0.6 : 1)
    }

    private var tag: String? {
        if workout.isEmptySession { return String(localized: "abgebrochen") }
        if workout.isShortSession { return String(localized: "kurz") }
        if workout.source == .manual { return String(localized: "nachgetragen") }
        return nil
    }
}

/// Kennzahlen-Zeile eines Trainings, auch für die Liste unter dem Kalender.
enum WorkoutRowText {
    static func details(for workout: Workout, includesTime: Bool = true) -> String {
        let totals = workout.totals
        var parts: [String] = []
        if includesTime { parts.append(GravityFormat.time(workout.startedAt)) }
        parts.append(GravityFormat.duration(workout.duration()))
        if workout.isCardioSession {
            if totals.cardioMeters > 0 { parts.append(GravityFormat.distance(totals.cardioMeters)) }
        } else {
            parts.append(totals.workingSets == 1 ? String(localized: "1 Satz") : String(localized: "\(totals.workingSets) Sätze"))
            parts.append(GravityFormat.volume(totals.volume))
        }
        return parts.joined(separator: " · ")
    }
}

/// Kleines graues Kennzeichen hinter dem Titel, z. B. „kurz“ oder „nachgetragen“.
struct WorkoutTag: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(GravityColor.textSecondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(GravityColor.surfaceElevated, in: .capsule)
            .fixedSize()
    }
}

/// Hinweise über der Liste: abgebrochene Trainings aufräumen, Kurzeinheiten aus- oder einblenden.
struct HistoryCleanupPanel: View {
    let emptyCount: Int
    let shortCount: Int
    @Binding var hidesShortSessions: Bool
    let onCleanUp: () -> Void

    var body: some View {
        GravityPanel {
            if emptyCount > 0 {
                row(
                    title: emptyCount == 1
                        ? String(localized: "1 abgebrochenes Training")
                        : String(localized: "\(emptyCount) abgebrochene Trainings"),
                    detail: String(localized: "Ohne abgehakten Satz, zählen nicht mit"),
                    action: String(localized: "Aufräumen"),
                    perform: onCleanUp
                )
            }
            if shortCount > 0 {
                row(
                    title: shortCount == 1 ? String(localized: "1 Kurzeinheit") : String(localized: "\(shortCount) Kurzeinheiten"),
                    detail: hidesShortSessions
                        ? String(localized: "Unter 5 min, in der Liste ausgeblendet")
                        : String(localized: "Unter 5 min, meist Tests"),
                    action: hidesShortSessions ? String(localized: "Einblenden") : String(localized: "Ausblenden")
                ) {
                    hidesShortSessions.toggle()
                }
            }
        }
    }

    private func row(title: String, detail: String, action: String, perform: @escaping () -> Void) -> some View {
        HStack(spacing: GravitySpacing.small) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(GravityColor.textSecondary)
            }
            Spacer(minLength: GravitySpacing.small)
            Button(action, action: perform)
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.plain)
                .foregroundStyle(GravityColor.Action.secondary)
                .padding(.horizontal, GravitySpacing.small)
                .padding(.vertical, 6)
                .background(GravityColor.surfaceElevated, in: .capsule)
        }
    }
}

/// Einstieg in Gravity Wrapped mit Kontext: welches Jahr, was drin steckt.
struct WrappedTeaser: View {
    let year: Int
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: GravitySpacing.small) {
                Image(systemName: "sparkles")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(GravityColor.Data.records)
                    .frame(width: 44, height: 44)
                    .background(GravityColor.Data.records.opacity(0.16), in: .rect(cornerRadius: GravityRadius.icon, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Dein Jahr \(String(year))")
                        .font(.headline)
                        .foregroundStyle(GravityColor.textPrimary)
                    Text("Gravity Wrapped: Trainings, Rekorde und Lieblingsübungen im Rückblick")
                        .font(.footnote)
                        .foregroundStyle(GravityColor.textSecondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(GravityColor.textTertiary)
            }
            .padding(GravitySpacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .panelSurface()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Öffnet den Jahresrückblick")
    }
}
