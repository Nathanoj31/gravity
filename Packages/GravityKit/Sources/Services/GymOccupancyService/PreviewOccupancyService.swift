import Foundation

/// Attrappe mit einer typischen Woche für Previews, Tests und den Simulator.
public struct PreviewOccupancyService: GymOccupancyProviding {
    public var fails: Bool

    public init(fails: Bool = false) {
        self.fails = fails
    }

    public func weekOccupancy(forceRefresh: Bool) async throws -> GymWeekOccupancy {
        if fails { throw GymOccupancyError.unavailable }
        return Self.sample()
    }

    public static func sample(now: Date = .now, calendar: Calendar = .current) -> GymWeekOccupancy {
        let today = GymWeekday(date: now, calendar: calendar)
        let currentHour = calendar.component(.hour, from: now)
        let todayIndex = GymWeekday.allCases.firstIndex(of: today) ?? 0
        var days: [GymWeekday: [OccupancySlot]] = [:]
        for (index, day) in GymWeekday.allCases.enumerated() {
            let weekend = day == .sat || day == .sun
            days[day] = (6...22).map { hour in
                let evening = Double(max(0, 6 - abs(hour - 18)))
                let noon = Double(max(0, 3 - abs(hour - 12)))
                let base = weekend ? 20 + noon * 10 : 10 + evening * 12 + noon * 4
                let percentage = Int(min(base, 95))
                let isToday = index == todayIndex
                return OccupancySlot(
                    hour: hour,
                    percentage: percentage,
                    level: percentage > 60 ? "HIGH" : percentage > 30 ? "NORMAL" : "LOW",
                    isCurrent: isToday && hour == currentHour,
                    isFuture: index > todayIndex || (isToday && hour > currentHour)
                )
            }
        }
        return GymWeekOccupancy(fetchedAt: now, days: days)
    }
}
