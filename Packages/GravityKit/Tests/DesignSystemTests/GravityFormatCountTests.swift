import DesignSystem
import Testing

struct GravityFormatCountTests {
    @Test func usesSingularOnlyForOne() {
        #expect(GravityFormat.count(1, "Trainingstag", "Trainingstage") == "1 Trainingstag")
        #expect(GravityFormat.count(3, "Trainingstag", "Trainingstage") == "3 Trainingstage")
        #expect(GravityFormat.count(0, "Übung", "Übungen") == "0 Übungen")
    }
}
