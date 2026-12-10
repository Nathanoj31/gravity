import Domain
import Foundation
import Testing

/// Gym-Tasche vor dem Training (WO-32).
struct GymBagTests {
    private let calendar = Calendar(identifier: .gregorian)
    private let legDay = UUID()
    private let pushDay = UUID()

    private func bag() -> GymBag {
        var bag = GymBag()
        bag.add("Kopfhörer")
        bag.add("Gürtel", planDayIDs: [legDay])
        bag.add("  kopfhörer ")
        bag.add("   ")
        return bag
    }

    @Test func itemsMatchThePlanDay() {
        let bag = bag()
        #expect(bag.items.map(\.name) == ["Kopfhörer", "Gürtel"])
        #expect(bag.items(for: legDay).map(\.name) == ["Kopfhörer", "Gürtel"])
        #expect(bag.items(for: pushDay).map(\.name) == ["Kopfhörer"])
        #expect(bag.items(for: nil).map(\.name) == ["Kopfhörer"])
    }

    @Test func packingResetsOnTheNextDay() throws {
        var bag = bag()
        let item = try #require(bag.items.first)
        let today = Date(timeIntervalSince1970: 1_765_000_000)
        let tomorrow = today.addingTimeInterval(86_400)
        bag.togglePacked(item, on: today, calendar: calendar)
        #expect(bag.isPacked(item, on: today, calendar: calendar))
        #expect(!bag.isPacked(item, on: tomorrow, calendar: calendar))
        bag.togglePacked(item, on: today, calendar: calendar)
        #expect(!bag.isPacked(item, on: today, calendar: calendar))
    }

    @Test func planDaysCanBeToggled() throws {
        var bag = bag()
        let belt = try #require(bag.items.last)
        bag.toggle(pushDay, for: belt)
        #expect(bag.items(for: pushDay).count == 2)
        bag.makeAlwaysNeeded(belt)
        #expect(bag.items(for: nil).count == 2)
        bag.remove(belt)
        #expect(bag.items.count == 1)
    }

    @Test func storageRoundTrips() {
        let bag = bag()
        #expect(GymBag(data: bag.data) == bag)
        #expect(GymBag(data: Data()) == GymBag())
    }
}
