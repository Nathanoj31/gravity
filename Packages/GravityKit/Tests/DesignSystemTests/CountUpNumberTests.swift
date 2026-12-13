@testable import DesignSystem
import Testing

struct CountUpNumberTests {
    @Test func readsDecimalWithUnit() throws {
        let number = try #require(CountUpNumber("12,4 t"))
        #expect(number.value == 12.4)
        #expect(number.suffix == " t")
        #expect(number.text(at: 1) == "12,4 t")
        #expect(number.text(at: 0) == "0,0 t")
    }

    @Test func keepsThousandsGrouping() throws {
        let number = try #require(CountUpNumber("3.240 kg"))
        #expect(number.value == 3240)
        #expect(number.text(at: 1) == "3.240 kg")
        #expect(number.text(at: 0.5) == "1.620 kg")
    }

    @Test func keepsPrefix() throws {
        let number = try #require(CountUpNumber("Ø 82 kg"))
        #expect(number.prefix == "Ø ")
        #expect(number.text(at: 1) == "Ø 82 kg")
    }

    @Test func skipsTimesAndTextWithoutNumber() {
        #expect(CountUpNumber("1:05 h") == nil)
        #expect(CountUpNumber("–") == nil)
        #expect(CountUpNumber("0 kg") == nil)
    }
}
