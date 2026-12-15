import GymOccupancyService
import SwiftUI
import WatchLink
import WidgetKit

/// Komplikationen und Smart-Stack-Kacheln der Watch (Wahl D vom 15.12.2026: alle Sorten zur Auswahl).
///
/// Heute (Plan-Tag), Woche (Serie + Wochenziel), Auslastung und ein gemischter Überblick.
/// Alle lesen den Überblick, den die Watch-App vom iPhone bekommt (`WatchDashboardStore`, App Group);
/// die Auslastung laden sie selbst. Ein Tipp öffnet Gravity auf der passenden Seite.
@main
struct GravityWatchWidgets: WidgetBundle {
    var body: some Widget {
        WatchTodayWidget()
        WatchWeekWidget()
        WatchOccupancyWidget()
        WatchOverviewWidget()
    }
}

// MARK: - Zeitleiste

struct WatchWidgetEntry: TimelineEntry {
    let date: Date
    let dashboard: WatchDashboard?
    let gym: WatchGymStatus?
    let relevance: TimelineEntryRelevance?
    var gtg: WatchGtGState?
}

/// Eine Zeitleiste für alle Komplikationen: stündliche Einträge, damit Ruhetag, Wochenwechsel und
/// Auslastung von selbst weiterlaufen. Mit `loadsOccupancy` holt sie die Auslastung live.
struct WatchWidgetProvider: TimelineProvider {
    var loadsOccupancy = false

    func placeholder(in context: Context) -> WatchWidgetEntry {
        WatchWidgetEntry(date: .now, dashboard: .preview, gym: nil, relevance: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (WatchWidgetEntry) -> Void) {
        let dashboard = context.isPreview ? .preview : WatchDashboardStore().load()
        completion(WatchWidgetEntry(date: .now, dashboard: dashboard, gym: nil, relevance: nil))
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<WatchWidgetEntry>) -> Void) {
        let store = WatchDashboardStore()
        let dashboard = store.load()
        let gtg = store.loadGtG()
        let loadsOccupancy = loadsOccupancy
        Task {
            var occupancy: GymWeekOccupancy?
            if loadsOccupancy, let gym = dashboard?.gym, gym.showsOccupancy {
                occupancy = await WatchOccupancyLoader.load(clubID: gym.clubID)
            }
            let calendar = Calendar.current
            let now = Date.now
            let start = calendar.dateInterval(of: .hour, for: now)?.start ?? now
            let entries: [WatchWidgetEntry] = (0..<6).compactMap { offset in
                guard let date = offset == 0 ? now : calendar.date(byAdding: .hour, value: offset, to: start) else { return nil }
                let gym = dashboard.map { WatchGymStatus(occupancy: occupancy, gym: $0.gym, now: date) }
                return WatchWidgetEntry(
                    date: date,
                    dashboard: dashboard,
                    gym: gym,
                    relevance: WatchWidgetRelevance.score(dashboard: dashboard, gym: gym, at: date),
                    gtg: gtg
                )
            }
            // Auslastung ändert sich stündlich: dann neu laden; sonst reicht der Abgleich über die App.
            let refresh = calendar.date(byAdding: .hour, value: loadsOccupancy ? 1 : 6, to: start) ?? now
            completion(Timeline(entries: entries, policy: .after(refresh)))
        }
    }
}

/// Smart Stack „passt sich an“: An Trainingstagen rückt Gravity vor dem Gym nach oben, sonst bleibt es unten.
enum WatchWidgetRelevance {
    static func score(dashboard: WatchDashboard?, gym: WatchGymStatus?, at date: Date) -> TimelineEntryRelevance? {
        guard let today = dashboard?.today else { return nil }
        let isTrainingDay = !today.isRestDay(at: date) && today.doneToday(at: date) == nil
        guard isTrainingDay else { return TimelineEntryRelevance(score: 0.1) }
        // Offen und wenig los: guter Moment; voll: etwas weniger dringend.
        guard let gym, gym.isOpen else { return TimelineEntryRelevance(score: 0.3) }
        // Auslastung unbekannt: neutral, ohne eine erfundene Zahl.
        guard let percentage = gym.percentage else { return TimelineEntryRelevance(score: 0.6, duration: 3_600) }
        let quiet = 1 - Float(min(percentage, 100)) / 100
        return TimelineEntryRelevance(score: 0.5 + quiet * 0.5, duration: 3_600)
    }
}

// MARK: - Widgets

struct WatchTodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GravityWatchToday", provider: WatchWidgetProvider()) { entry in
            WatchTodayComplication(entry: entry)
                .widgetURL(WatchPageLink.url(.today))
                .containerBackground(.black, for: .widget)
        }
        .configurationDisplayName("Heute dran")
        .description("Plan-Tag mit Wochenstand, Tipp startet Gravity.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
    }
}

struct WatchWeekWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GravityWatchWeek", provider: WatchWidgetProvider()) { entry in
            WatchWeekComplication(entry: entry)
                .widgetURL(WatchPageLink.url(.week))
                .containerBackground(.black, for: .widget)
        }
        .configurationDisplayName("Woche und Serie")
        .description("Serie in Wochen und Wochenziel je Baustein.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
    }
}

struct WatchOccupancyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GravityWatchOccupancy", provider: WatchWidgetProvider(loadsOccupancy: true)) { entry in
            WatchOccupancyComplication(entry: entry)
                .widgetURL(WatchPageLink.url(.gym))
                .containerBackground(.black, for: .widget)
        }
        .configurationDisplayName("Auslastung")
        .description("Wie voll das Gym gerade ist und bis wann offen.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
    }
}

struct WatchOverviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GravityWatchOverview", provider: WatchWidgetProvider(loadsOccupancy: true)) { entry in
            WatchOverviewComplication(entry: entry)
                .widgetURL(WatchPageLink.url(.today))
                .containerBackground(.black, for: .widget)
        }
        .configurationDisplayName("Gravity Überblick")
        .description("Plan-Tag, Serie, Auslastung und GtG auf einen Blick. Passt sich im Smart Stack an.")
        .supportedFamilies([.accessoryRectangular, .accessoryInline])
    }
}

// MARK: - Vorschau

extension WatchDashboard {
    /// Beispielwerte für Galerie und Platzhalter.
    static var preview: WatchDashboard {
        let pull = PlanDay(
            id: UUID(),
            name: "Pull",
            exercises: [Exercise(name: "Klimmzüge", sets: "4×6"), Exercise(name: "Rudern", sets: "3×8")],
            minutes: 65
        )
        return WatchDashboard(
            today: Today(planName: "PPL", day: pull, scheduledDate: nil, days: [pull]),
            week: Week(
                streakWeeks: 6,
                parts: [Part(key: "gym", name: "Gym", done: 2, target: 3), Part(key: "gtg", name: "GtG", done: 1, target: 3)],
                isReached: false,
                weekStart: Calendar.current.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
            ),
            gym: Gym(showsOccupancy: true, clubID: "", hours: []),
            lastWorkout: nil
        )
    }
}
