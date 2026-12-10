import GymOccupancyService
import HomeWidgetService
import SwiftUI
import WidgetKit

/// Homescreen-Widget „Überblick“ (SY-06): Serie, Wochenziel und die Auslastung im Gym.
/// Die übrigen Widgets zur Auswahl stehen in HomeWidgetVariants.swift.
///
/// Serie und Wochenziel rechnet das Widget aus den Trainingstagen, die die App in die App Group schreibt.
/// Die Auslastung lädt es selbst von der Website, damit sie auch ohne geöffnete App aktuell ist.
struct HomeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: HomeWidgetStore.widgetKind, provider: HomeWidgetProvider()) { entry in
            HomeWidgetView(entry: entry)
                .containerBackground(WidgetColor.background, for: .widget)
                .widgetURL(URL(string: "gravity://home"))
        }
        .configurationDisplayName("Überblick")
        .description("Serie, Wochenziel und wie voll es gerade im Gym ist.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// Farben wie im DesignSystem (Bevel-Palette), ohne das DesignSystem einzubinden.
enum WidgetColor {
    static let background = Color(red: 31 / 255, green: 32 / 255, blue: 36 / 255)
    static let surface = Color(red: 51 / 255, green: 53 / 255, blue: 60 / 255)
    static let secondary = Color.white.opacity(0.62)
    static let tertiary = Color.white.opacity(0.45)
    /// `GravityColor.Data.strength`
    static let strength = Color(red: 234 / 255, green: 121 / 255, blue: 77 / 255)
    /// `GravityColor.Status.warning` (Serie)
    static let streak = Color(red: 242 / 255, green: 168 / 255, blue: 66 / 255)
    /// `GravityColor.Status.success`
    static let success = Color(red: 123 / 255, green: 194 / 255, blue: 144 / 255)
    /// `GravityColor.Data.home` (Zuhause-Einheiten)
    static let home = Color(red: 167 / 255, green: 139 / 255, blue: 250 / 255)
    /// `GravityColor.Data.occupancy`
    static let occupancy = Color(red: 160 / 255, green: 140 / 255, blue: 240 / 255)
    /// `GravityColor.accentDefault` (Start-Taste im Widget „Heute“)
    static let accent = Color(red: 1, green: 48 / 255, blue: 48 / 255)
}

// MARK: - Daten

struct HomeWidgetEntry: TimelineEntry {
    let date: Date
    /// `nil`, wenn die App noch nichts geschrieben hat oder die App Group fehlt.
    let status: HomeWidgetStatus?
    let occupancy: WidgetOccupancy?
    /// Nächster Plan-Tag für das Widget „Heute“; `nil` ohne Plan.
    var upNext: HomeWidgetUpNext?
}

/// Auslastung für einen Zeitpunkt: laufende Stunde laut Website bzw. erwarteter Wert für spätere Stunden.
struct WidgetOccupancy: Hashable {
    enum State: Hashable {
        case live(OccupancySlot)
        case expected(OccupancySlot)
        case closed(opensAt: Int?)
    }

    let state: State
    /// Heutige Stunden für das Mini-Diagramm (mittleres Widget).
    let hours: [OccupancySlot]
    /// Stunde, die im Diagramm hervorgehoben wird.
    let highlightedHour: Int?
}

struct HomeWidgetProvider: TimelineProvider {
    private let store = HomeWidgetStore()

    func placeholder(in context: Context) -> HomeWidgetEntry {
        HomeWidgetEntry(
            date: .now,
            status: HomeWidgetStatus(
                goal: .init(days: 2, sessions: 2, target: 3),
                streakWeeks: 4,
                trainedWeekdays: [true, false, true, false, false, false, false]
            ),
            occupancy: WidgetOccupancy(
                state: .live(OccupancySlot(hour: 18, percentage: 38)),
                hours: [12, 18, 24, 30, 28, 26, 31, 38, 47, 58, 64, 52, 36, 22, 12].enumerated().map {
                    OccupancySlot(hour: 8 + $0.offset, percentage: $0.element)
                },
                highlightedHour: 15
            ),
            upNext: HomeWidgetUpNext(planName: "Push Pull Beine", dayName: "Pull", dayID: UUID(), exerciseCount: 5, setCount: 17)
        )
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (HomeWidgetEntry) -> Void) {
        let sample = placeholder(in: context)
        if context.isPreview {
            completion(sample)
            return
        }
        Task {
            let entries = await makeEntries(now: .now)
            completion(entries.first ?? sample)
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<HomeWidgetEntry>) -> Void) {
        Task {
            let now = Date.now
            let entries = await makeEntries(now: now)
            // Alle 30 Minuten neu laden; dazwischen tragen die stündlichen Einträge die erwarteten Werte.
            completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(30 * 60))))
        }
    }

    /// Ein Eintrag jetzt, je einer zu jeder vollen Stunde der nächsten drei Stunden und einer um Mitternacht
    /// (Wochenwechsel am Montag).
    private func makeEntries(now: Date) async -> [HomeWidgetEntry] {
        let snapshot = store.load()
        let week = await loadOccupancy(snapshot: snapshot)
        let calendar = Calendar.current
        var dates = [now]
        if let hour = calendar.dateInterval(of: .hour, for: now)?.end {
            dates += (0..<3).compactMap { calendar.date(byAdding: .hour, value: $0, to: hour) }
        }
        if let midnight = calendar.dateInterval(of: .day, for: now)?.end {
            dates.append(midnight)
        }
        return dates.sorted().map { date in
            HomeWidgetEntry(
                date: date,
                status: snapshot?.status(now: date),
                occupancy: week.map { occupancy(from: $0, at: date, isFirst: date == now, calendar: calendar) },
                upNext: snapshot?.upNext
            )
        }
    }

    private func loadOccupancy(snapshot: HomeWidgetSnapshot?) async -> GymWeekOccupancy? {
        // Ohne Stand aus der App gilt die Voreinstellung: Auslastung an, Club Ettlingen.
        guard snapshot?.showsOccupancy ?? true else { return nil }
        let clubID = snapshot?.clubID ?? GymSettings.defaultClubID
        let service = FitnessFirstOccupancyService(clubID: { clubID }, cacheDuration: 0)
        return try? await service.weekOccupancy(forceRefresh: true)
    }

    private func occupancy(from week: GymWeekOccupancy, at date: Date, isFirst: Bool, calendar: Calendar) -> WidgetOccupancy {
        let today = week.slots(on: GymWeekday(date: date, calendar: calendar))
        let hour = calendar.component(.hour, from: date)
        if isFirst, calendar.isDateInToday(week.fetchedAt), let current = week.current {
            return WidgetOccupancy(state: .live(current), hours: today, highlightedHour: current.hour)
        }
        if let slot = today.first(where: { $0.hour == hour }) {
            return WidgetOccupancy(state: .expected(slot), hours: today, highlightedHour: hour)
        }
        let opensAt = today.first { $0.hour > hour }?.hour
        return WidgetOccupancy(state: .closed(opensAt: opensAt), hours: today, highlightedHour: nil)
    }
}

// MARK: - Darstellung

struct HomeWidgetView: View {
    let entry: HomeWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let status = entry.status {
            switch family {
            case .systemMedium:
                HStack(spacing: 16) {
                    GoalColumn(status: status)
                    Divider().overlay(Color.white.opacity(0.08))
                    OccupancyColumn(occupancy: entry.occupancy, showsChart: true)
                }
            default:
                SmallLayout(status: status, occupancy: entry.occupancy)
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: "flame")
                    .font(.title2)
                    .foregroundStyle(WidgetColor.streak)
                Spacer(minLength: 0)
                Text("Öffne Gravity einmal, damit das Widget deine Trainings kennt.")
                    .font(.footnote)
                    .foregroundStyle(WidgetColor.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

/// Kleines Widget: Serie oben, Wochenziel als Ring, Auslastung unten.
private struct SmallLayout: View {
    let status: HomeWidgetStatus
    let occupancy: WidgetOccupancy?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                StreakLabel(weeks: status.streakWeeks)
                Spacer(minLength: 4)
                GoalRing(status: status, size: 46)
            }
            Spacer(minLength: 6)
            if let occupancy {
                OccupancyLabel(occupancy: occupancy, compact: true)
            } else {
                WeekDots(trained: status.trainedWeekdays, home: status.homeWeekdays)
            }
        }
    }
}

private struct GoalColumn: View {
    let status: HomeWidgetStatus

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 10) {
                GoalRing(status: status, size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Wochenziel")
                        .font(.caption)
                        .foregroundStyle(WidgetColor.secondary)
                    Text(goalText)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(status.goal.isReached ? WidgetColor.success : .white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
            }
            Spacer(minLength: 0)
            StreakLabel(weeks: status.streakWeeks)
            WeekDots(trained: status.trainedWeekdays, home: status.homeWeekdays)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var goalText: String {
        let goal = status.goal
        if goal.isReached {
            return goal.surplus > 0 ? "Geschafft, +\(goal.surplus)" : "Geschafft"
        }
        return goal.remaining == 1 ? "Noch 1 Tag" : "Noch \(goal.remaining) Tage"
    }
}

private struct OccupancyColumn: View {
    let occupancy: WidgetOccupancy?
    let showsChart: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let occupancy {
                OccupancyLabel(occupancy: occupancy, compact: false)
                Spacer(minLength: 0)
                if showsChart, !occupancy.hours.isEmpty {
                    OccupancyBars(hours: occupancy.hours, highlightedHour: occupancy.highlightedHour)
                }
            } else {
                Label("Auslastung", systemImage: "person.3.fill")
                    .font(.caption)
                    .foregroundStyle(WidgetColor.secondary)
                Spacer(minLength: 0)
                Text("Gerade nicht verfügbar")
                    .font(.footnote)
                    .foregroundStyle(WidgetColor.tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Bausteine

/// „5 Wochen“ mit Flamme; Serie wie im Home-Tab.
struct StreakLabel: View {
    let weeks: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Image(systemName: "flame.fill")
                    .foregroundStyle(weeks > 0 ? WidgetColor.streak : WidgetColor.tertiary)
                Text("\(weeks)")
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
            }
            Text(weeks == 1 ? "Woche Serie" : "Wochen Serie")
                .font(.caption2)
                .foregroundStyle(WidgetColor.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Ring mit Trainingstagen gegen das Wochenziel.
struct GoalRing: View {
    let status: HomeWidgetStatus
    let size: CGFloat
    var lineWidth: CGFloat = 5

    var body: some View {
        ZStack {
            Circle().stroke(WidgetColor.strength.opacity(0.2), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: status.goal.fraction)
                .stroke(status.goal.isReached ? WidgetColor.success : WidgetColor.strength, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(status.goal.days)/\(status.goal.target)")
                .font(.system(size: size * 0.28, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .minimumScaleFactor(0.7)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("\(status.goal.days) von \(status.goal.target) Trainingstagen")
    }
}

/// Montag bis Sonntag als Punkte; Gym-Tage gefüllt, Tage nur mit Zuhause-Einheit als violetter Ring.
struct WeekDots: View {
    let trained: [Bool]
    var home: [Bool] = []
    private let letters = ["M", "D", "M", "D", "F", "S", "S"]

    var body: some View {
        HStack(spacing: 5) {
            ForEach(Array(trained.enumerated()), id: \.offset) { index, isTrained in
                VStack(spacing: 2) {
                    Circle()
                        .fill(isTrained ? WidgetColor.strength : WidgetColor.surface)
                        .overlay {
                            if !isTrained, home.indices.contains(index), home[index] {
                                Circle().strokeBorder(WidgetColor.home, lineWidth: 1.5)
                            }
                        }
                        .frame(width: 9, height: 9)
                    Text(letters[index % letters.count])
                        .font(.system(size: 8, weight: .medium))
                        .foregroundStyle(WidgetColor.tertiary)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Auslastung als Zahl mit Einordnung wie im Home-Tab, z. B. „38 % Normal“.
struct OccupancyLabel: View {
    let occupancy: WidgetOccupancy
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Label(caption, systemImage: "person.3.fill")
                .font(.caption2)
                .foregroundStyle(WidgetColor.secondary)
                .lineLimit(1)
            switch occupancy.state {
            case .live(let slot), .expected(let slot):
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(slot.percentage) %")
                        .font(.system(compact ? .title3 : .title, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    Text(slot.levelText)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WidgetColor.occupancy)
                        .lineLimit(1)
                }
            case .closed(let opensAt):
                Text(opensAt.map { "Ab \($0) Uhr" } ?? "Geschlossen")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
            }
        }
    }

    private var caption: String {
        switch occupancy.state {
        case .live: "Gym jetzt"
        case .expected: "Gym erwartet"
        case .closed: "Gym"
        }
    }
}

/// Heutige Stunden als feine Balken in Violett, die aktuelle bzw. erwartete Stunde kräftig.
struct OccupancyBars: View {
    let hours: [OccupancySlot]
    let highlightedHour: Int?
    var height: CGFloat = 34

    var body: some View {
        let peak = max(hours.map(\.percentage).max() ?? 1, 1)
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(hours) { slot in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(WidgetColor.occupancy.opacity(opacity(for: slot)))
                    .frame(height: max(3, height * CGFloat(slot.percentage) / CGFloat(peak)))
            }
        }
        .frame(height: height, alignment: .bottom)
        .accessibilityHidden(true)
    }

    private func opacity(for slot: OccupancySlot) -> Double {
        guard let highlightedHour else { return 0.45 }
        if slot.hour == highlightedHour { return 1 }
        return slot.hour < highlightedHour ? 0.3 : 0.55
    }
}
