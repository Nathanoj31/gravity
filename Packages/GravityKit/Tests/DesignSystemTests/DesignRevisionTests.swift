@testable import DesignSystem
import Foundation
import Testing

struct DesignRevisionTests {
    private func freshDefaults() throws -> UserDefaults {
        let name = "DesignRevisionTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func setsRoundFourDefaultsOnce() throws {
        let defaults = try freshDefaults()
        defaults.set(SurfaceStyle.boxes.rawValue, forKey: SurfaceStyle.storageKey)
        defaults.set(FontChoice.system.rawValue, forKey: FontChoice.storageKey)

        DesignRevision.applyDefaultsIfNeeded(defaults)
        #expect(defaults.string(forKey: SurfaceStyle.storageKey) == SurfaceStyle.cornerMarks.rawValue)
        #expect(defaults.string(forKey: FontChoice.storageKey) == FontChoice.sora.rawValue)
        #expect(defaults.string(forKey: BackdropTheme.storageKey) == BackdropTheme.oled.rawValue)

        // Danach bleibt eine neue Wahl erhalten.
        defaults.set(FontChoice.spaceGrotesk.rawValue, forKey: FontChoice.storageKey)
        DesignRevision.applyDefaultsIfNeeded(defaults)
        #expect(defaults.string(forKey: FontChoice.storageKey) == FontChoice.spaceGrotesk.rawValue)
    }

    @Test func customFontsUsePostScriptNamesPerWeight() {
        #expect(FontChoice.sora.postScriptName(.semibold) == "Sora-SemiBold")
        #expect(FontChoice.spaceGrotesk.postScriptName(.heavy) == "SpaceGrotesk-Bold")
        #expect(FontChoice.system.postScriptName(.bold) == nil)
    }
}
