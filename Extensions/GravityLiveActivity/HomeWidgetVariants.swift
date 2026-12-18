import GymOccupancyService
import HomeWidgetService
import SwiftUI
import WidgetKit

// Widgets zur Auswahl neben dem „Überblick“ (SY-06). Jonathan wollte nicht eine Variante festlegen,
// sondern alle selbst in der Widget-Galerie aussuchen: „Heute“, „Wochenziel“ und „Auslastung“,
// je klein und mittel. Alle nutzen denselben `HomeWidgetProvider` und dieselben Bausteine.

/// Nächster Tag des Splits mit Start-Taste; mittel zusätzlich die Auslastung.
struct UpNextWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: HomeWidgetStore.upNextWidgetKind, provider: HomeWidgetProvider()) { entry in
            UpNextWidgetView(entry: entry)
                .gravityWidgetBackground()
        }
        .configurationDisplayName("Heute")
        .description("Welcher Plan-Tag dran ist, mit Start-Taste.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// Trainingstage gegen das Wochenziel und die Serie.
struct WeekGoalWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: HomeWidgetStore.weekWidgetKind, provider: HomeWidgetProvider(loadsOccupancy: false)) { entry in
            WeekGoalWidgetView(entry: entry)
                .gravityWidgetBackground()
                .widgetURL(URL(string: "gravity://home"))
        }
        .configurationDisplayName("Wochenziel")
        .description("Trainingstage diese Woche und deine Serie.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// Nur die Gym-Auslastung mit dem Tagesverlauf.
struct OccupancyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: HomeWidgetStore.occupancyWidgetKind, provider: HomeWidgetProvider()) { entry in
            OccupancyWidgetView(entry: entry)
                .gravityWidgetBackground()
                .widgetURL(URL(string: "gravity://home"))
        }
        .configurationDisplayName("Auslastung")
        .description("Wie voll es gerade im Gym ist und wie es heute weitergeht.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Heute

struct UpNextWidgetView: View {
    let entry: HomeWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let upNext = entry.upNext {
                switch family {
                case .systemMedium:
                    HStack(spacing: 16) {
                        UpNextColumn(upNext: upNext, now: entry.date, status: nil, showsButtonTitle: true)
                        Divider().overlay(Color.white.opacity(0.08))
                        if let occupancy = entry.occupancy {
                            VStack(alignment: .leading, spacing: 8) {
                                OccupancyLabel(occupancy: occupancy, compact: false)
                                Spacer(minLength: 0)
                                if !occupancy.hours.isEmpty {
                                    OccupancyBars(hours: occupancy.hours, highlightedHour: occupancy.highlightedHour)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        } else if let status = entry.status {
                            VStack(alignment: .leading, spacing: 8) {
                                StreakLabel(weeks: status.streakWeeks)
                                Spacer(minLength: 0)
                                WeekDots(trained: status.trainedWeekdays, home: status.homeWeekdays)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                default:
                    UpNextColumn(upNext: upNext, now: entry.date, status: entry.status, showsButtonTitle: false)
                }
            } else {
                WidgetMessage(
                    systemImage: "list.bullet.rectangle",
                    text: entry.status == nil
                        ? "Öffne Gravity einmal, damit das Widget deine Pläne kennt."
                        : "Noch kein Plan. Leg im Training-Tab einen an."
                )
            }
        }
        .widgetURL(entry.upNext?.startURL ?? URL(string: "gravity://training"))
    }
}

/// „Heute · PPL“, Tag groß, Umfang und die Start-Taste.
private struct UpNextColumn: View {
    let upNext: HomeWidgetUpNext
    let now: Date
    /// Nur im kleinen Widget: Wochenziel und Serie unten links neben der Taste.
    let status: HomeWidgetStatus?
    let showsButtonTitle: Bool

    var body: some View {
        let done = upNext.doneToday(now: now)
        VStack(alignment: .leading, spacing: 1) {
            Text("\(done == nil ? "Heute" : "Als Nächstes") · \(upNext.planName)")
                .font(.widget(.caption2, weight: .semibold))
                .foregroundStyle(WidgetColor.secondary)
                .lineLimit(1)
            Text(upNext.dayName)
                .font(.widget(.title2, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(done.map { "\($0) erledigt" } ?? detail)
                .font(.widget(.caption2, weight: done == nil ? .regular : .semibold))
                .foregroundStyle(done == nil ? WidgetColor.secondary : WidgetColor.success)
                .lineLimit(1)
            Spacer(minLength: 4)
            if showsButtonTitle {
                Label("Starten", systemImage: "play.fill")
                    .font(.widget(.subheadline, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .widgetButtonBackground(isProminent: done == nil, in: .capsule)
            } else {
                HStack(alignment: .bottom) {
                    if let status {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(status.goal.days) von \(status.goal.target) Tagen")
                                .font(.widget(.caption2))
                                .foregroundStyle(WidgetColor.secondary)
                            Label("\(status.streakWeeks) Wo.", systemImage: "flame.fill")
                                .font(.widget(.caption2, weight: .semibold))
                                .foregroundStyle(.white)
                                .labelStyle(TintedIconLabelStyle(tint: WidgetColor.streak))
                        }
                        .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "play.fill")
                        .font(.widget(.body, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .widgetButtonBackground(isProminent: done == nil, in: .circle)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var detail: String {
        let exercises = upNext.exerciseCount == 1 ? "1 Übung" : "\(upNext.exerciseCount) Übungen"
        guard upNext.setCount > 0 else { return exercises }
        return "\(exercises) · \(upNext.setCount == 1 ? "1 Satz" : "\(upNext.setCount) Sätze")"
    }
}

// MARK: - Wochenziel

struct WeekGoalWidgetView: View {
    let entry: HomeWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let status = entry.status {
            switch family {
            case .systemMedium:
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Diese Woche")
                                .font(.widget(.caption))
                                .foregroundStyle(WidgetColor.secondary)
                            HStack(alignment: .firstTextBaseline, spacing: 5) {
                                Text("\(status.goal.days) / \(status.goal.target)")
                                    .font(.widget(.title, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(.white)
                                Text(status.goal.days == 1 ? "Trainingstag" : "Trainingstage")
                                    .font(.widget(.footnote))
                                    .foregroundStyle(WidgetColor.secondary)
                            }
                        }
                        Spacer(minLength: 4)
                        Label("\(status.streakWeeks) Wo.", systemImage: "flame.fill")
                            .font(.widget(.subheadline, weight: .bold))
                            .foregroundStyle(.white)
                            .labelStyle(TintedIconLabelStyle(tint: status.streakWeeks > 0 ? WidgetColor.streak : WidgetColor.tertiary))
                    }
                    Spacer(minLength: 6)
                    LargeWeekDots(trained: status.trainedWeekdays, todayIndex: todayIndex)
                }
            default:
                VStack(spacing: 0) {
                    GoalRing(status: status, size: 84, lineWidth: 9)
                    Spacer(minLength: 6)
                    WeekDots(trained: status.trainedWeekdays, home: status.homeWeekdays)
                }
                .frame(maxWidth: .infinity)
            }
        } else {
            WidgetMessage(systemImage: "flame", text: "Öffne Gravity einmal, damit das Widget deine Trainings kennt.")
        }
    }

    /// Montag = 0.
    private var todayIndex: Int {
        (Calendar.current.component(.weekday, from: entry.date) + 5) % 7
    }
}

/// Mo–So als große Kreise mit Haken, heute mit weißem Rand.
private struct LargeWeekDots: View {
    let trained: [Bool]
    let todayIndex: Int
    private let labels = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(trained.enumerated()), id: \.offset) { index, isTrained in
                VStack(spacing: 4) {
                    ZStack {
                        Circle().fill(isTrained ? WidgetColor.strength : WidgetColor.surface)
                        if isTrained {
                            Image(systemName: "checkmark")
                                .font(.widget(.caption2, weight: .heavy))
                                .foregroundStyle(.white)
                        }
                    }
                    .overlay {
                        if index == todayIndex {
                            Circle().strokeBorder(.white.opacity(0.8), lineWidth: 2)
                        }
                    }
                    .frame(width: 30, height: 30)
                    Text(labels[index % labels.count])
                        .font(.widget(size: 10, weight: index == todayIndex ? .bold : .medium))
                        .foregroundStyle(index == todayIndex ? .white : WidgetColor.tertiary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Auslastung

struct OccupancyWidgetView: View {
    let entry: HomeWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let occupancy = entry.occupancy {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .top) {
                    OccupancyLabel(occupancy: occupancy, compact: false)
                    Spacer(minLength: 4)
                    if family == .systemMedium, let status = entry.status {
                        VStack(alignment: .trailing, spacing: 1) {
                            Text("\(status.goal.days)/\(status.goal.target) Tage")
                                .font(.widget(.caption2))
                                .foregroundStyle(WidgetColor.secondary)
                            Label("\(status.streakWeeks) Wo.", systemImage: "flame.fill")
                                .font(.widget(.caption2, weight: .semibold))
                                .foregroundStyle(.white)
                                .labelStyle(TintedIconLabelStyle(tint: WidgetColor.streak))
                        }
                    }
                }
                if let outlook = occupancy.outlook {
                    Text(outlook)
                        .font(.widget(.caption2))
                        .foregroundStyle(WidgetColor.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if !occupancy.hours.isEmpty {
                    OccupancyBars(
                        hours: occupancy.hours,
                        highlightedHour: occupancy.highlightedHour,
                        height: family == .systemMedium ? 52 : 44
                    )
                    if family == .systemMedium, let first = occupancy.hours.first, let last = occupancy.hours.last {
                        HStack {
                            Text("\(first.hour)")
                            Spacer()
                            Text("\(occupancy.hours[occupancy.hours.count / 2].hour)")
                            Spacer()
                            Text("\(last.hour)")
                        }
                        .font(.widget(size: 9, weight: .medium))
                        .foregroundStyle(WidgetColor.tertiary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            WidgetMessage(systemImage: "person.3.fill", text: "Auslastung gerade nicht verfügbar oder in Gravity ausgeschaltet.")
        }
    }
}

extension WidgetOccupancy {
    /// „Am vollsten um 18 Uhr“ bzw. „Wird ruhiger“ wie auf der Home-Karte, sonst `nil`.
    var outlook: String? {
        guard case .live(let current) = state else {
            if case .expected(let slot) = state { return Self.outlook(from: slot, hours: hours) }
            return nil
        }
        return Self.outlook(from: current, hours: hours)
    }

    private static func outlook(from current: OccupancySlot, hours: [OccupancySlot]) -> String? {
        let later = hours.filter { $0.hour > current.hour }
        guard let peak = later.max(by: { $0.percentage < $1.percentage }) else { return nil }
        if peak.percentage >= current.percentage + 10 { return "Am vollsten um \(peak.hour) Uhr" }
        if peak.percentage <= current.percentage - 10 { return "Wird ruhiger" }
        return nil
    }
}

// MARK: - Gemeinsame Bausteine

/// Hinweis, wenn dem Widget Daten fehlen.
struct WidgetMessage: View {
    let systemImage: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: systemImage)
                .font(.widget(.title2))
                .foregroundStyle(WidgetColor.secondary)
            Spacer(minLength: 0)
            Text(text)
                .font(.widget(.footnote))
                .foregroundStyle(WidgetColor.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// Symbol in eigener Farbe, Text in der Vordergrundfarbe.
struct TintedIconLabelStyle: LabelStyle {
    let tint: Color

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.icon.foregroundStyle(tint)
            configuration.title
        }
    }
}
