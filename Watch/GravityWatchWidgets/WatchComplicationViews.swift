import SwiftUI
import WatchLink
import WidgetKit

// Komplikationen wie im Entwurf „Zifferblatt-Komplikationen“ (15.12.2026), je Familie eine Form:
// rund (Ring + kurzer Wert), Ecke, Zeile und groß (Smart Stack).

private extension WatchWidgetEntry {
    var today: WatchDashboard.Today? { dashboard?.today }
    var week: WatchDashboard.Week? { dashboard?.week.current(at: date) }

    /// Plan-Tag für die Anzeige; am Ruhetag der nächste mit Wochentag.
    var dayLine: String? {
        guard let today else { return nil }
        if today.isRestDay(at: date) {
            guard let weekday = today.scheduledDate?.formatted(.dateTime.weekday(.abbreviated)) else {
                return String(localized: "Ruhetag · \(today.day.name)")
            }
            return String(localized: "Ruhetag · \(weekday) \(today.day.name)")
        }
        return today.day.name
    }

    var weekFraction: Double {
        guard let week, week.target > 0 else { return 0 }
        return Double(week.done) / Double(week.target)
    }

    var weekText: String {
        guard let week else { return "–" }
        return "\(week.done)/\(week.target)"
    }
}

/// Ohne Daten vom iPhone: kurzer Hinweis statt leerer Fläche.
private struct NoDataComplication: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Text("Gravity").font(.watch(.headline)).foregroundStyle(WatchColor.accent)
                Text("Öffne Gravity einmal auf der Uhr.").font(.watch(.caption2))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryInline:
            Text("Gravity")
        default:
            Image(systemName: "dumbbell.fill").widgetAccentable()
        }
    }
}

/// Ring wie in der App, mit Wert in der Mitte.
private struct ComplicationRing<Center: View>: View {
    let fraction: Double
    let color: Color
    @ViewBuilder let center: Center

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.25), lineWidth: 4)
            Circle()
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(color, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .widgetAccentable()
            center
        }
        .padding(2)
    }
}

// MARK: - Heute

struct WatchTodayComplication: View {
    let entry: WatchWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let today = entry.today, let line = entry.dayLine {
            switch family {
            case .accessoryCircular:
                ComplicationRing(fraction: entry.weekFraction, color: WatchColor.accent) {
                    Text(today.isRestDay(at: entry.date) ? "Ruhe" : today.day.name)
                        .font(.watch(size: 12, weight: .bold))
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .padding(.horizontal, 4)
                }
            case .accessoryCorner:
                Image(systemName: "play.fill")
                    .font(.title3)
                    .foregroundStyle(WatchColor.accent)
                    .widgetAccentable()
                    .widgetLabel { Text(line) }
            case .accessoryInline:
                Label(line, systemImage: "play.fill")
            default:
                VStack(alignment: .leading, spacing: 1) {
                    HStack {
                        Text("Heute dran").watchCaption(WatchColor.strength)
                        Spacer()
                        if let minutes = today.day.minutes {
                            Text("\(minutes) Min").font(.watch(.caption2)).foregroundStyle(WatchColor.tertiary)
                        }
                    }
                    Text(today.isRestDay(at: entry.date) ? line : "\(today.day.name) · \(WatchCount.exercises(today.day.exercises.count))")
                        .font(.watch(.headline, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(today.day.exercises.prefix(3).map(\.name).joined(separator: ", "))
                        .font(.watch(.caption2))
                        .foregroundStyle(WatchColor.tertiary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            NoDataComplication()
        }
    }
}

// MARK: - Woche und Serie

struct WatchWeekComplication: View {
    let entry: WatchWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let week = entry.week {
            switch family {
            case .accessoryCircular:
                ComplicationRing(fraction: entry.weekFraction, color: week.isReached ? WatchColor.success : WatchColor.accent) {
                    VStack(spacing: -2) {
                        Image(systemName: "flame.fill").font(.system(size: 10)).foregroundStyle(WatchColor.streak)
                        Text(entry.weekText).font(.watch(size: 12, weight: .bold)).monospacedDigit()
                    }
                }
            case .accessoryCorner:
                Text("\(week.streakWeeks)")
                    .font(.watch(size: 18, weight: .bold))
                    .widgetLabel {
                        Gauge(value: entry.weekFraction) { Text("Woche") }
                            .tint(WatchColor.accent)
                    }
            case .accessoryInline:
                Label("\(WatchCount.weeks(week.streakWeeks)) · \(entry.weekText)", systemImage: "flame.fill")
            default:
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill").foregroundStyle(WatchColor.streak)
                        Text(WatchCount.weeks(week.streakWeeks)).font(.watch(.headline, weight: .bold))
                        Spacer()
                        Text(entry.weekText).font(.watch(.caption, weight: .bold)).monospacedDigit()
                    }
                    ForEach(week.parts.prefix(2)) { part in
                        HStack(spacing: 6) {
                            Text(part.name)
                                .font(.watch(.caption2))
                                .foregroundStyle(part.isGym ? Color.white : WatchColor.part(key: part.key))
                                .frame(width: 52, alignment: .leading)
                                .lineLimit(1)
                            WatchSegmentBar(filled: part.done, total: part.target, color: WatchColor.part(key: part.key), height: 5)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            NoDataComplication()
        }
    }
}

// MARK: - Auslastung

struct WatchOccupancyComplication: View {
    let entry: WatchWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let gym = entry.gym {
            let percent = gym.percentage.map { "\($0)%" } ?? (gym.isOpen ? "–" : "zu")
            switch family {
            case .accessoryCircular:
                ComplicationRing(fraction: Double(gym.percentage ?? 0) / 100, color: WatchColor.occupancy) {
                    Text(percent).font(.watch(size: 12, weight: .bold)).foregroundStyle(WatchColor.occupancy)
                }
            case .accessoryCorner:
                Text(percent)
                    .font(.watch(size: 15, weight: .bold))
                    .foregroundStyle(WatchColor.occupancy)
                    .widgetLabel { Text(gym.isOpen ? gym.title : (gym.notice ?? gym.title)) }
            case .accessoryInline:
                Label(gym.isOpen ? "\(gym.title) · \(percent)" : (gym.notice ?? gym.title), systemImage: "chart.bar.fill")
            default:
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("Gym").watchCaption(WatchColor.occupancy)
                        Spacer()
                        Text(gym.isOpen ? "\(gym.title) · \(percent)" : gym.title)
                            .font(.watch(.caption, weight: .semibold))
                    }
                    OccupancyBars(bars: gym.bars)
                        .frame(height: 26)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            NoDataComplication()
        }
    }
}

// MARK: - Überblick (gemischt)

struct WatchOverviewComplication: View {
    let entry: WatchWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let dashboard = entry.dashboard {
            switch family {
            case .accessoryInline:
                Text([entry.dayLine, entry.gym?.percentage.map { "\($0) %" }, "🔥\(dashboard.week.streakWeeks)"]
                    .compactMap { $0 }
                    .joined(separator: " · "))
            default:
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 4) {
                        Image(systemName: "play.fill").font(.caption2).foregroundStyle(WatchColor.accent)
                        Text(entry.dayLine ?? String(localized: "Kein Plan"))
                            .font(.watch(.headline, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Spacer(minLength: 4)
                        Image(systemName: "flame.fill").font(.caption2).foregroundStyle(WatchColor.streak)
                        Text("\(dashboard.week.streakWeeks)").font(.watch(.caption, weight: .bold))
                        Text("· \(entry.weekText)").font(.watch(.caption2)).foregroundStyle(WatchColor.tertiary)
                    }
                    HStack(spacing: 4) {
                        if let gym = entry.gym {
                            RoundedRectangle(cornerRadius: 1).fill(WatchColor.occupancy).frame(width: 3, height: 10)
                            Text(gym.isOpen ? [gym.title, gym.percentage.map { "\($0) %" }].compactMap { $0 }.joined(separator: " ") : gym.title)
                                .font(.watch(.caption2))
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        if let gtg = entry.gtg, gtg.isEnabled {
                            Text("GtG \(gtg.done(at: entry.date))/\(gtg.target)")
                                .font(.watch(.caption2, weight: .semibold))
                                .foregroundStyle(WatchColor.strength)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            NoDataComplication()
        }
    }
}

/// Zahl mit Einzahl/Mehrzahl, z. B. „1 Woche“ / „3 Wochen“.
enum WatchCount {
    static func weeks(_ count: Int) -> String {
        count == 1 ? String(localized: "1 Woche") : String(localized: "\(count) Wochen")
    }

    static func exercises(_ count: Int) -> String {
        count == 1 ? String(localized: "1 Übung") : String(localized: "\(count) Übungen")
    }
}
