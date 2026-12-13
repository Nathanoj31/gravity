import Analytics
import DesignSystem
import Domain
import InsightsEngine
import Persistence
import SwiftUI

/// Trainings eines Tages: Tagesüberschrift, darunter die Einheiten in einem Panel.
struct HistoryDay: Identifiable, Equatable {
    let day: Date
    let entries: [HistoryEntry]

    var id: Date { day }

    /// Teilt Einträge (neueste zuerst) in Tage auf, die Reihenfolge bleibt erhalten.
    static func group(_ entries: [HistoryEntry], calendar: Calendar = .gravity) -> [HistoryDay] {
        var days: [HistoryDay] = []
        for entry in entries {
            let day = calendar.startOfDay(for: entry.startedAt)
            if let last = days.last, last.day == day {
                days[days.count - 1] = HistoryDay(day: day, entries: last.entries + [entry])
            } else {
                days.append(HistoryDay(day: day, entries: [entry]))
            }
        }
        return days
    }
}

/// Ein Tag im Verlauf als Station einer Zeitleiste: Punkt und Linie links, Datum als Überschrift (einmal, nicht je Training),
/// darunter die Einheiten mit Symbol und Uhrzeit.
/// Reiner Wert als Eingabe: SwiftUI zeichnet den Tag nur neu, wenn sich seine Einträge ändern.
struct HistoryDaySection: View {
    let day: HistoryDay
    /// Abstand zum nächsten Tag; die Linie der Zeitleiste läuft durch ihn hindurch.
    var spacingBelow: CGFloat = GravitySpacing.small

    var body: some View {
        HStack(alignment: .top, spacing: GravitySpacing.small) {
            TimelineRail(
                color: day.entries.contains { !$0.isCardio } ? GravityColor.Data.strength : GravityColor.Data.cardio,
                extendsBy: spacingBelow
            )
            VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                HStack(alignment: .firstTextBaseline) {
                    Text(day.day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(GravityFormat.locale)))
                        .font(.gravity(.subheadline, weight: .semibold))
                        .foregroundStyle(GravityColor.textSecondary)
                    Spacer(minLength: GravitySpacing.xSmall)
                    if day.entries.count > 1 {
                        Text(GravityFormat.count(day.entries.count, "Einheit", "Einheiten"))
                            .font(.gravity(.footnote))
                            .foregroundStyle(GravityColor.textTertiary)
                    }
                }
                .accessibilityAddTraits(.isHeader)

                // Jede Einheit als eigene Zeile mit Eckmarken (Runde 5, Wahl 10B vom 13.12.2026).
                VStack(spacing: GravitySpacing.xSmall) {
                    ForEach(day.entries) { entry in
                        NavigationLink(value: HistoryRoute.workout(entry.id)) {
                            HStack(spacing: GravitySpacing.small) {
                                WorkoutBadge(isCardio: entry.isCardio)
                                WorkoutRow(entry: entry)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.gravity(.footnote, weight: .semibold))
                                    .foregroundStyle(GravityColor.textTertiary)
                            }
                            .padding(.horizontal, GravitySpacing.medium)
                            .padding(.vertical, GravitySpacing.small)
                            .contentShape(.rect)
                            .panelSurface()
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

/// Zeitleiste links neben einem Tag: Punkt auf Höhe des Datums, darunter eine Linie bis zum nächsten Tag.
private struct TimelineRail: View {
    let color: Color
    let extendsBy: CGFloat

    var body: some View {
        VStack(spacing: GravitySpacing.xxSmall) {
            Circle()
                .fill(color)
                .frame(width: 10, height: 10)
                .shadow(color: color.opacity(0.7), radius: 5)
                .padding(.top, 5)
            Rectangle()
                .fill(GravityColor.gridLine)
                .frame(width: 2)
                .frame(maxHeight: .infinity)
                .padding(.bottom, -extendsBy)
        }
        .frame(width: 12)
        .accessibilityHidden(true)
    }
}

/// Symbol links in einer Trainingszeile: Kraft orange, Cardio türkis. Das Datum steht in der Tagesüberschrift.
struct WorkoutBadge: View {
    let isCardio: Bool

    var body: some View {
        let color = isCardio ? GravityColor.Data.cardio : GravityColor.Data.strength
        Image(systemName: isCardio ? "figure.walk" : "dumbbell.fill")
            .font(.gravity(.subheadline, weight: .bold))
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
    let entry: HistoryEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: GravitySpacing.xSmall) {
                Text(entry.title)
                    .font(.gravity(.body, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(2)
                if let tag = entry.tag {
                    WorkoutTag(title: tag)
                }
            }
            Text(entry.details)
                .font(.gravity(.footnote))
                .monospacedDigit()
                .foregroundStyle(GravityColor.textSecondary)
        }
        .padding(.vertical, 2)
        .opacity(entry.isEmpty || entry.isShort ? 0.6 : 1)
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
            parts.append(GravityFormat.count(totals.workingSets, "Satz", "Sätze"))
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
            .font(.gravity(.caption2, weight: .semibold))
            .foregroundStyle(GravityColor.textSecondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .outlineBackground(.capsule)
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
                    title: GravityFormat.count(emptyCount, "abgebrochenes Training", "abgebrochene Trainings"),
                    detail: String(localized: "Ohne abgehakten Satz, zählen nicht mit"),
                    action: String(localized: "Aufräumen"),
                    perform: onCleanUp
                )
            }
            if shortCount > 0 {
                row(
                    title: GravityFormat.count(shortCount, "Kurzeinheit", "Kurzeinheiten"),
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
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                Text(detail)
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            Spacer(minLength: GravitySpacing.small)
            Button(action, action: perform)
                .font(.gravity(.subheadline, weight: .semibold))
                .buttonStyle(.plain)
                .foregroundStyle(GravityColor.Action.secondary)
                .padding(.horizontal, GravitySpacing.small)
                .padding(.vertical, 6)
                .outlineBackground(.capsule)
        }
    }
}

/// Einstieg ins Monats-Wrapped (AN-22) in den ersten sieben Tagen des neuen Monats.
struct MonthWrappedTeaser: View {
    let month: ReviewMonth
    let summary: String
    let onOpen: () -> Void

    var body: some View {
        StoryTeaserCard(
            eyebrow: String(localized: "Monats-Wrapped"),
            title: WrappedText.monthName(month.month),
            summary: summary,
            onOpen: onOpen
        )
    }

    /// Vom 1. bis 7. eines Monats der Vormonat, sofern es darin Trainings gab.
    static func seasonalMonth(available: [ReviewMonth], now: Date = .now, calendar: Calendar = .gravity) -> ReviewMonth? {
        guard calendar.component(.day, from: now) <= 7 else { return nil }
        let previous = ReviewMonth.previous(to: now, calendar: calendar)
        return available.contains(previous) ? previous : nil
    }

    static func summary(month: ReviewMonth, digests: [WorkoutDigest], calendar: Calendar = .gravity) -> String {
        let inMonth = digests.filter {
            calendar.component(.year, from: $0.startedAt) == month.year && calendar.component(.month, from: $0.startedAt) == month.month
        }
        var parts = [
            GravityFormat.count(inMonth.count, "Training", "Trainings"),
            GravityFormat.volume(inMonth.reduce(0) { $0 + $1.volume }),
        ]
        let records = inMonth.reduce(0) { $0 + $1.personalRecords }
        if records > 0 {
            parts.append(GravityFormat.count(records, "Rekord", "Rekorde"))
        }
        return parts.joined(separator: " · ")
    }
}

/// Einstieg in Gravity Wrapped als farbige Vorschaukarte mit den wichtigsten Zahlen des Jahres.
struct WrappedTeaser: View {
    let year: Int
    /// Zahlen in einer Zeile, z. B. „148 Trainings · 612 t · 38 Rekorde“.
    let summary: String
    let onOpen: () -> Void

    var body: some View {
        StoryTeaserCard(
            eyebrow: String(localized: "Gravity Wrapped"),
            title: String(year),
            summary: summary,
            onOpen: onOpen
        )
    }

    /// „148 Trainings · 612 t · 38 Rekorde“ aus den gezählten Trainings des Jahres; Rekorde nur, wenn es welche gab.
    static func summary(year: Int, digests: [WorkoutDigest], calendar: Calendar = .gravity) -> String {
        let inYear = digests.filter { calendar.component(.year, from: $0.startedAt) == year }
        var parts = [
            GravityFormat.count(inYear.count, "Training", "Trainings"),
            GravityFormat.volume(inYear.reduce(0) { $0 + $1.volume }),
        ]
        let records = inYear.reduce(0) { $0 + $1.personalRecords }
        if records > 0 {
            parts.append(GravityFormat.count(records, "Rekord", "Rekorde"))
        }
        return parts.joined(separator: " · ")
    }
}

/// Ein Monat im Verlauf: Überschrift mit Kurzfassung, darunter die Tage.
/// Ein Tipp auf den Monatsnamen öffnet ihn als Monats-Wrapped (AN-22).
struct HistoryMonthSection: View {
    let month: HistoryMonth
    let days: [HistoryDay]
    var onOpenStory: ((ReviewMonth) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack(alignment: .firstTextBaseline) {
                if let onOpenStory {
                    Button {
                        onOpenStory(reviewMonth)
                    } label: {
                        HStack(spacing: 6) {
                            monthTitle
                            Image(systemName: "play.circle.fill")
                                .font(.gravity(.subheadline))
                                .foregroundStyle(GravityColor.textTertiary)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Öffnet den Monat als Story")
                } else {
                    monthTitle
                }
                Spacer()
                Text(month.summary)
                    .font(.gravity(.footnote, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textTertiary)
            }
            .padding(.horizontal, GravitySpacing.xxSmall)
            ForEach(days) { day in
                HistoryDaySection(day: day, spacingBelow: day.id == days.last?.id ? 0 : GravitySpacing.small)
            }
        }
    }

    private var monthTitle: some View {
        Text(GravityFormat.month(month.month))
            .font(GravityFont.sectionTitle)
            .foregroundStyle(GravityColor.textPrimary)
    }

    private var reviewMonth: ReviewMonth {
        let calendar = Calendar.gravity
        return ReviewMonth(year: calendar.component(.year, from: month.month), month: calendar.component(.month, from: month.month))
    }
}
