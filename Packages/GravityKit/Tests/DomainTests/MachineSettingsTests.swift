import Domain
import Foundation
import Testing

struct MachineSettingsTests {
    @Test func storesOnlyFilledItemsAndReadsThemBack() throws {
        let settings = MachineSettings(items: [
            .init(name: " Sitz ", value: "4"),
            .init(name: "Lehne", value: ""),
            .init(name: "Polster", value: "B"),
        ])
        let storage = try #require(settings.storageString)
        let restored = MachineSettings(storage: storage)
        #expect(restored.items.map(\.name) == ["Sitz", "Polster"])
        #expect(restored.summary == "Sitz 4 · Polster B")
    }

    @Test func emptyOrBrokenStorageIsEmpty() {
        #expect(MachineSettings(items: [.init(name: "Sitz", value: " ")]).storageString == nil)
        #expect(MachineSettings(storage: nil).isEmpty)
        #expect(MachineSettings(storage: "kaputt").isEmpty)
    }
}
