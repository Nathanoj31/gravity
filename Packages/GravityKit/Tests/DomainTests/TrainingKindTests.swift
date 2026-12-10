import Domain
import Testing

struct TrainingKindTests {
    @Test func missingOrUnknownValueIsGym() {
        #expect(TrainingKind(storedValue: nil) == .gym)
        #expect(TrainingKind(storedValue: "unbekannt") == .gym)
        #expect(TrainingKind(storedValue: "home") == .home)
        #expect(TrainingKind(storedValue: "gtg") == .gtg)
    }

    @Test func builtInRoutineIDsStayStable() {
        #expect(HomeRoutine.handstand.id == "handstand")
        #expect(HomeRoutine.saturday.id == "samstag")
    }
}
