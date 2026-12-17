import Foundation
@testable import GymOccupancyService
import Testing

/// Ausschnitt der echten Clubseite (Fitness First Ettlingen, 15.12.2026), gekürzt.
private func entry(_ label: String, _ value: String) -> String {
    """
    <article >  <div class="coh-container" > <div class="coh-row coh-row-xs coh-row-visible-xs"
    data-coh-row-match-heights="{&quot;xs&quot;:{&quot;target&quot;:&quot;none&quot;}}">
    <div class="coh-row-inner date-item ff-coh-row-inner"> <div class="coh-column coh-col-xs coh-col-xs-push-0">
    <p class="coh-paragraph">\(label)</p> </div> <div class="coh-column coh-ce-3e97b0a8 coh-col-xs">
    <p class="coh-paragraph">\(value)</p> </div> </div> </div> </div> </article>
    """
}

private let sampleHTML = """
<html><body><div id="block-something-else"><p class="coh-paragraph">Montag</p><p class="coh-paragraph">1:00 - 2:00</p></div>
<div id="block-views-block-club-opening-times-block-1" class="settings-tray-editable"><div class="views-element-container">
\(entry("Montag", "6:00 - 23:00"))\(entry("Dienstag", "6:00 - 23:00"))\(entry("Mittwoch", "6:00 - 23:00"))
\(entry("Donnerstag", "6:00 - 23:00"))\(entry("Freitag", "6:00 - 23:00"))\(entry("Samstag", "8:00 - 20:00"))
\(entry("Sonntag", "8:00 - 20:00"))
</div></div>
<div id="block-views-block-club-opening-times-holidays-block-1" class="settings-tray-editable"><div class="views-element-container">
\(entry("Donnerstag, 24.12.2026", "9:00 - 14:00"))\(entry("Freitag, 25.12.2026", "9:00 - 18:00"))
\(entry("Samstag, 26.12.2026", "9:00 - 18:00"))\(entry("Donnerstag, 31.12.2026", "9:00 - 14:00"))
\(entry("Freitag, 01.01.2027", "12:00 - 18:00"))\(entry("Mittwoch, 06.01.2027", "geschlossen"))
</div></div>
<div id="block-footer"><p class="coh-paragraph">Samstag</p><p class="coh-paragraph">0:00 - 1:00</p></div></body></html>
"""

private var berlin: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .current
    return calendar
}

private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
    berlin.date(from: DateComponents(year: year, month: month, day: day, hour: 7)) ?? .distantPast
}

struct OpeningHoursParserTests {
    @Test func readsWeekAndHolidays() throws {
        let hours = try OpeningHoursParser().parse(sampleHTML)
        #expect(hours.regularHours(on: .mon) == DayHours(opens: 360, closes: 1380))
        #expect(hours.regularHours(on: .sat) == DayHours(opens: 480, closes: 1200))
        #expect(hours.special.count == 6)
        #expect(hours.special.first == SpecialHours(year: 2026, month: 12, day: 24, hours: DayHours(opens: 540, closes: 840)))
        #expect(hours.special.last?.hours.isClosed == true)
    }

    @Test func otherBlocksAreIgnored() throws {
        let hours = try OpeningHoursParser().parse(sampleHTML)
        #expect(hours.regularHours(on: .sat)?.opens == 480)
    }

    @Test func changedPageThrows() {
        #expect(throws: GymOccupancyError.self) {
            try OpeningHoursParser().parse("<html><p class=\"coh-paragraph\">Montag</p></html>")
        }
    }

    @Test func weekdayRanges() {
        #expect(OpeningHoursParser.weekdays(in: "Montag - Freitag") == [.mon, .tue, .wed, .thu, .fri])
        #expect(OpeningHoursParser.weekdays(in: "Sonntag") == [.sun])
    }

    @Test func earlyClosing() throws {
        let hours = try OpeningHoursParser().parse(sampleHTML)
        // Heiligabend: 14:00 statt 23:00.
        #expect(hours.closesEarly(on: day(2026, 12, 24), calendar: berlin)?.hours.closes == 840)
        // 2. Weihnachtstag ist Samstag: 18:00 statt 20:00 zählt auch.
        #expect(hours.closesEarly(on: day(2026, 12, 26), calendar: berlin) != nil)
        // Normaler Tag.
        #expect(hours.closesEarly(on: day(2026, 12, 22), calendar: berlin) == nil)
        // Ganz geschlossen.
        #expect(hours.closesEarly(on: day(2027, 1, 6), calendar: berlin)?.hours.isClosed == true)
        #expect(hours.hours(on: day(2026, 12, 24), calendar: berlin)?.text == "9:00 – 14:00")
    }

    @Test func weeklySummaryGroupsDays() throws {
        let hours = try OpeningHoursParser().parse(sampleHTML)
        let summary = hours.weeklySummary
        #expect(summary.map { $0.days } == ["Mo – Fr", "Sa, So"])
    }
}

struct OpeningHoursServiceTests {
    private func defaults() -> String {
        "opening-hours-\(UUID().uuidString)"
    }

    @Test func loadsAndCaches() async {
        let store = defaults()
        let counter = Counter()
        let service = FitnessFirstOpeningHoursService(slug: { "ettlingen" }, suiteName: store, loader: { request in
            await counter.increment()
            #expect(request.url?.absoluteString == "https://www.fitnessfirst.de/clubs/ettlingen")
            return (Data(sampleHTML.utf8), URLResponse())
        })
        let first = await service.openingHours(forceRefresh: false)
        let second = await service.openingHours(forceRefresh: false)
        #expect(first?.special.count == 6)
        #expect(second == first)
        #expect(await counter.value == 1)
        #expect(await service.cachedOpeningHours() == first)
    }

    @Test func failureKeepsOldValue() async {
        let store = defaults()
        let good = FitnessFirstOpeningHoursService(slug: { "ettlingen" }, suiteName: store, loader: { _ in
            (Data(sampleHTML.utf8), URLResponse())
        })
        let saved = await good.openingHours(forceRefresh: false)
        let broken = FitnessFirstOpeningHoursService(slug: { "ettlingen" }, suiteName: store, loader: { _ in
            (Data("<html>neu</html>".utf8), URLResponse())
        })
        #expect(await broken.openingHours(forceRefresh: true) == saved)
        let offline = FitnessFirstOpeningHoursService(slug: { "ettlingen" }, suiteName: defaults(), loader: { _ in
            throw URLError(.notConnectedToInternet)
        })
        #expect(await offline.openingHours(forceRefresh: false) == nil)
    }

    /// Ein gescheiterter Abruf wird nicht bei jedem Aufruf wiederholt, und nach einer Sperre ruht er ganz.
    @Test func waitsAfterFailureAndBlock() async {
        let counter = Counter()
        let offline = FitnessFirstOpeningHoursService(slug: { "ettlingen" }, suiteName: defaults(), loader: { _ in
            await counter.increment()
            throw URLError(.notConnectedToInternet)
        })
        _ = await offline.openingHours(forceRefresh: false)
        _ = await offline.openingHours(forceRefresh: false)
        #expect(await counter.value == 1)

        let blockedCounter = Counter()
        let blocked = FitnessFirstOpeningHoursService(slug: { "ettlingen" }, suiteName: defaults(), loader: { request in
            await blockedCounter.increment()
            let response = HTTPURLResponse(url: request.url!, statusCode: 403, httpVersion: nil, headerFields: nil)!
            return (Data(), response)
        })
        #expect(await blocked.openingHours(forceRefresh: true) == nil)
        #expect(await blocked.openingHours(forceRefresh: true) == nil)
        #expect(await blockedCounter.value == 1)
    }
}

private actor Counter {
    private(set) var value = 0
    func increment() { value += 1 }
}
