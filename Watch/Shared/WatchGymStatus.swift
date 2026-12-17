import Foundation
import GymOccupancyService
import WatchLink

/// Fertige Werte für die Seite „Gym“ und die Auslastungs-Komplikationen (Variante A Tagesverlauf).
///
/// Die Auslastung lädt die Watch live von der Fitness-First-Website (gleicher Dienst wie am iPhone);
/// die Öffnungszeiten kommen fertig vom iPhone.
struct WatchGymStatus: Equatable, Sendable {
    struct Bar: Equatable, Identifiable, Sendable {
        let hour: Int
        let percentage: Int
        let phase: Phase

        var id: Int { hour }
    }

    enum Phase: Equatable, Sendable {
        case past, current, upcoming, typical
    }

    /// „Wenig los“, „Geschlossen“ …
    let title: String
    /// „32 % · offen bis 23:00“
    let subtitle: String
    /// Hinweis in Orange, z. B. „Heute nur bis 14:00“ oder „Öffnet morgen 8:00“.
    let notice: String?
    let percentage: Int?
    let isOpen: Bool
    /// Balken des Tages: heute, wenn offen, sonst der nächste Öffnungstag (blass).
    let bars: [Bar]
    /// Fußzeile unter den Balken, z. B. „Ø morgen · voll ab ca. 17 Uhr“.
    let footnote: String?

    var firstHour: Int? { bars.first?.hour }
    var lastHour: Int? { bars.last.map { $0.hour + 1 } }

    // swiftlint:disable:next function_body_length
    init(occupancy: GymWeekOccupancy?, gym: WatchDashboard.Gym?, now: Date = .now, calendar: Calendar = .current) {
        let todayHours = gym?.hours(on: now, calendar: calendar)
        let minute = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        let openByHours = todayHours.map { !$0.isClosed && minute >= $0.opens && minute < $0.closes }
        let today = GymWeekday(date: now, calendar: calendar)
        let status = occupancy?.todayStatus(now: now, calendar: calendar)
        var current: OccupancySlot?
        if case .open(let slot) = status { current = slot }
        let isOpen = openByHours ?? (current != nil)
        self.isOpen = isOpen

        if isOpen {
            percentage = current?.percentage
            title = current?.levelText ?? String(localized: "Offen")
            let until = todayHours.map { String(localized: "offen bis \($0.closesText)") }
            subtitle = [current.map { "\($0.percentage) %" }, until].compactMap { $0 }.joined(separator: " · ")
            notice = todayHours?.isSpecial == true ? todayHours.map { String(localized: "Heute nur bis \($0.closesText)") } : nil
            bars = (occupancy?.slots(on: today) ?? []).map { slot in
                let phase: Phase = if slot.isCurrent {
                    .current
                } else if slot.hour <= calendar.component(.hour, from: now) {
                    .past
                } else {
                    .upcoming
                }
                return Bar(hour: slot.hour, percentage: slot.percentage, phase: phase)
            }
            footnote = nil
        } else {
            percentage = nil
            title = String(localized: "Geschlossen")
            subtitle = ""
            let next = Self.nextOpening(gym: gym, now: now, minute: minute, calendar: calendar)
            notice = next?.text
            let day = next.map { GymWeekday(date: $0.day, calendar: calendar) } ?? today.next
            let slots = occupancy?.slots(on: day) ?? []
            bars = slots.map { Bar(hour: $0.hour, percentage: $0.percentage, phase: .typical) }
            let peak = slots.max { $0.percentage < $1.percentage }
            let label = next?.dayText ?? String(localized: "morgen")
            footnote = peak.map { String(localized: "Ø \(label) · am vollsten ca. \($0.hour) Uhr") }
        }
    }

    /// Nächste Öffnung laut Öffnungszeiten vom iPhone, z. B. „Öffnet morgen 8:00“.
    private static func nextOpening(
        gym: WatchDashboard.Gym?,
        now: Date,
        minute: Int,
        calendar: Calendar
    ) -> (text: String, day: Date, dayText: String)? {
        guard let gym else { return nil }
        for hours in gym.hours where !hours.isClosed {
            let isToday = calendar.isDate(hours.day, inSameDayAs: now)
            if isToday && minute >= hours.opens { continue }
            guard calendar.startOfDay(for: hours.day) >= calendar.startOfDay(for: now) else { continue }
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: now).map { calendar.isDate(hours.day, inSameDayAs: $0) } ?? false
            let dayText: String = if isToday {
                String(localized: "heute")
            } else if tomorrow {
                String(localized: "morgen")
            } else {
                hours.day.formatted(.dateTime.weekday(.abbreviated))
            }
            var text = String(localized: "Öffnet \(dayText) \(hours.opensText)")
            if hours.isSpecial { text += String(localized: " · nur bis \(hours.closesText)") }
            return (text, hours.day, dayText)
        }
        return nil
    }
}

/// Lädt die Auslastung auf der Uhr; App und Komplikationen teilen sich über die App Group einen
/// Zwischenspeicher (15 Minuten) und die Pause nach einer Sperre der Website.
enum WatchOccupancyLoader {
    private static let services = ServiceCache()

    static func load(clubID: String, forceRefresh: Bool = false) async -> GymWeekOccupancy? {
        let service = await services.service(for: clubID)
        return try? await service.weekOccupancy(forceRefresh: forceRefresh)
    }

    private actor ServiceCache {
        private var services: [String: FitnessFirstOccupancyService] = [:]

        func service(for clubID: String) -> FitnessFirstOccupancyService {
            if let service = services[clubID] { return service }
            let service = FitnessFirstOccupancyService(clubID: { clubID }, store: .appGroup)
            services[clubID] = service
            return service
        }
    }
}
