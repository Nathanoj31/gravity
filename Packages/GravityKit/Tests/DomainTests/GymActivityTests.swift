import Domain
import Testing

struct GymActivityTests {
    @Test func ownWorkoutsAlwaysCount() {
        #expect(GymActivity.isGymSession(source: .live, title: nil))
        #expect(GymActivity.isGymSession(source: .manual, title: "Gehen"))
    }

    @Test func onlyStrengthImportsCount() {
        #expect(GymActivity.isGymSession(source: .imported, title: GymActivity.strengthTraining))
        #expect(GymActivity.isGymSession(source: .imported, title: GymActivity.coreTraining))
        #expect(!GymActivity.isGymSession(source: .imported, title: "Gehen"))
        #expect(!GymActivity.isGymSession(source: .imported, title: "Laufen"))
        #expect(!GymActivity.isGymSession(source: .imported, title: nil))
    }
}
