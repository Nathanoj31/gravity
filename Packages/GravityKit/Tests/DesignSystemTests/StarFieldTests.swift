@testable import DesignSystem
import Foundation
import Testing

struct StarFieldTests {
    @Test func shiftStaysInsideOneTile() {
        #expect(StarField.shift(for: 0, tileHeight: 900) == 0)
        #expect(StarField.shift(for: 250, tileHeight: 900) == 250)
        #expect(StarField.shift(for: 900, tileHeight: 900) == 0)
        #expect(StarField.shift(for: 2_150, tileHeight: 900) == 350)
    }

    @Test func pullingDownPastTheTopKeepsTheSkySeamless() {
        // Überziehen oben: Inhalt rutscht 40 pt nach unten, die Sterne auch.
        #expect(StarField.shift(for: -40, tileHeight: 900) == 860)
    }
}
