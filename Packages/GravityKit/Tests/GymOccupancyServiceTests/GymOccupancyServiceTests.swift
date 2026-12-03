import Foundation
import GymOccupancyService
import Testing

struct GymOccupancyServiceTests {
    private let sample = """
    {
      "mon": { "openingHours": "06:00 - 23:00", "items": [
        { "startTime": "17:00", "endTime": "18:00", "percentage": 42, "level": "NORMAL", "isCurrent": false, "isFuture": false },
        { "startTime": "18:00", "endTime": "19:00", "percentage": 55.4, "level": "NORMAL", "isCurrent": true, "isFuture": false },
        { "startTime": "19:00", "endTime": "20:00", "percentage": 61, "level": "NORMAL", "isCurrent": false, "isFuture": true }
      ]},
      "tue": [
        { "startTime": "2026-12-02T08:00:00+01:00", "percentage": "12", "level": "LOW" }
      ]
    }
    """

    @Test func parsesWeekWithDifferentShapes() throws {
        let week = try OccupancyParser().parse(Data(sample.utf8))
        #expect(week.slots(on: .mon).count == 3)
        #expect(week.slots(on: .tue).first?.hour == 8)
        #expect(week.slots(on: .tue).first?.percentage == 12)
        let current = try #require(week.current)
        #expect(current.hour == 18)
        #expect(current.percentage == 55)
        #expect(week.slots(on: .sun).isEmpty)
    }

    @Test func findsNestedWeek() throws {
        let nested = Data(#"{ "data": { "wed": [ { "startTime": "10:00", "percentage": 5 } ] } }"#.utf8)
        let week = try OccupancyParser().parse(nested)
        #expect(week.slots(on: .wed).count == 1)
    }

    @Test func rejectsUnknownFormat() {
        #expect(throws: GymOccupancyError.unexpectedFormat) {
            try OccupancyParser().parse(Data(#"{ "status": "ok" }"#.utf8))
        }
        #expect(throws: GymOccupancyError.unexpectedFormat) {
            try OccupancyParser().parse(Data("<html></html>".utf8))
        }
    }

    @Test func cachesAndReportsHTTPErrors() async throws {
        let body = Data(sample.utf8)
        let counter = Counter()
        let service = FitnessFirstOccupancyService(clubID: { "123" }, loader: { request in
            await counter.increment()
            let response = HTTPURLResponse(url: try #require(request.url), statusCode: 200, httpVersion: nil, headerFields: nil)
            return (body, try #require(response))
        })
        _ = try await service.weekOccupancy(forceRefresh: false)
        _ = try await service.weekOccupancy(forceRefresh: false)
        #expect(await counter.value == 1)
        _ = try await service.weekOccupancy(forceRefresh: true)
        #expect(await counter.value == 2)

        let failing = FitnessFirstOccupancyService(clubID: { "123" }, loader: { request in
            let response = HTTPURLResponse(url: try #require(request.url), statusCode: 403, httpVersion: nil, headerFields: nil)
            return (Data(), try #require(response))
        })
        await #expect(throws: GymOccupancyError.unavailable) {
            try await failing.weekOccupancy(forceRefresh: false)
        }
    }

    @Test func previewHasCurrentHourOnlyWhenOpen() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        // Donnerstag, 3. Dezember 2026, 18:30 Uhr in Berlin.
        let date = Date(timeIntervalSince1970: 1_796_319_000)
        let week = PreviewOccupancyService.sample(now: date, calendar: calendar)
        #expect(GymWeekday(date: date, calendar: calendar) == .thu)
        #expect(week.current != nil)
    }
}

private actor Counter {
    private(set) var value = 0
    func increment() { value += 1 }
}
