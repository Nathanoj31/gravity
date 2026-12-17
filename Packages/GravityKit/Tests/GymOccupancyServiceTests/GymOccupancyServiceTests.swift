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

    /// Aufbau der echten Antwort (Stand 04.12.2026): Woche unter `data`, Stunden unter `<tag>.data.items`.
    @Test func parsesFitnessFirstResponse() throws {
        let response = Data("""
        { "data": {
          "sun": { "data": { "startTime": "09:00:00", "endTime": "20:00:00", "items": [
            { "startTime": "09:00:00", "endTime": "10:00:00", "percentage": 9, "level": "LOW", "isCurrent": false, "isFuture": false }
          ]}, "isToday": false },
          "fri": { "data": { "startTime": "06:00:00", "endTime": "23:00:00", "items": [
            { "startTime": "10:00:00", "endTime": "11:00:00", "percentage": 18, "level": "LOW", "isCurrent": false, "isFuture": false },
            { "startTime": "11:00:00", "endTime": "12:00:00", "percentage": 20, "level": "LOW", "isCurrent": true, "isFuture": true },
            { "startTime": "12:00:00", "endTime": "13:00:00", "percentage": 31, "level": "NORMAL", "isCurrent": false, "isFuture": true }
          ]}, "isToday": true }
        }}
        """.utf8)
        let week = try OccupancyParser().parse(response)
        #expect(week.slots(on: .sun).count == 1)
        #expect(week.slots(on: .fri).count == 3)
        let current = try #require(week.current)
        #expect(current.hour == 11)
        #expect(current.percentage == 20)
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
        let clock = Clock()
        let service = FitnessFirstOccupancyService(clubID: { "123" }, now: { clock.now }, loader: { request in
            await counter.increment()
            let response = HTTPURLResponse(url: try #require(request.url), statusCode: 200, httpVersion: nil, headerFields: nil)
            return (body, try #require(response))
        })
        _ = try await service.weekOccupancy(forceRefresh: false)
        _ = try await service.weekOccupancy(forceRefresh: false)
        #expect(await counter.value == 1)
        // Neu laden direkt danach nutzt noch den Stand, nach über einer Minute fragt es wirklich ab.
        _ = try await service.weekOccupancy(forceRefresh: true)
        #expect(await counter.value == 1)
        clock.advance(by: 90)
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

    /// Nach einer Sperre (403) ruht jeder Abruf zwölf Stunden, auch in anderen Prozessen mit demselben Speicher.
    @Test func pausesAfterBlockAndSharesCache() async throws {
        let store = FitnessFirstStore(suiteName: "fitnessfirst-\(UUID().uuidString)")
        let body = Data(sample.utf8)
        let counter = Counter()
        let clock = Clock()
        let status = StatusBox(200)
        let loader: FitnessFirstOccupancyService.Loader = { request in
            await counter.increment()
            let code = status.value
            let response = HTTPURLResponse(url: try #require(request.url), statusCode: code, httpVersion: nil, headerFields: nil)
            return (body, try #require(response))
        }
        let app = FitnessFirstOccupancyService(clubID: { "123" }, store: store, now: { clock.now }, loader: loader)
        let first = try await app.weekOccupancy(forceRefresh: false)
        // Ein Widget (eigener Dienst, gleicher Speicher) nimmt den Stand der App, ohne abzufragen.
        let widget = FitnessFirstOccupancyService(clubID: { "123" }, store: store, now: { clock.now }, loader: loader)
        #expect(try await widget.weekOccupancy(forceRefresh: false) == first)
        #expect(await counter.value == 1)

        status.value = 403
        clock.advance(by: 20 * 60)
        // Gesperrt: Der Stand von heute bleibt, danach wird nicht mehr gefragt.
        #expect(try await widget.weekOccupancy(forceRefresh: false) == first)
        #expect(await counter.value == 2)
        #expect(store.isPaused(at: clock.now))
        clock.advance(by: 2 * 60 * 60)
        _ = try? await app.weekOccupancy(forceRefresh: true)
        #expect(await counter.value == 2)

        status.value = 200
        clock.advance(by: 11 * 60 * 60)
        _ = try await app.weekOccupancy(forceRefresh: false)
        #expect(await counter.value == 3)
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

private final class Clock: @unchecked Sendable {
    private let lock = NSLock()
    private var date = Date(timeIntervalSince1970: 1_796_310_000)
    var now: Date { lock.withLock { date } }
    func advance(by seconds: TimeInterval) { lock.withLock { date += seconds } }
}

private final class StatusBox: @unchecked Sendable {
    private let lock = NSLock()
    private var code: Int
    init(_ code: Int) { self.code = code }
    var value: Int {
        get { lock.withLock { code } }
        set { lock.withLock { code = newValue } }
    }
}

private actor Counter {
    private(set) var value = 0
    func increment() { value += 1 }
}
