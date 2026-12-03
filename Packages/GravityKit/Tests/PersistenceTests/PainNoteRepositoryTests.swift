import Domain
import Foundation
import Persistence
import SwiftData
import Testing

@MainActor
struct PainNoteRepositoryTests {
    private let container: ModelContainer
    private let repository: SwiftDataPainNoteRepository

    init() throws {
        container = try GravityModelContainer.make(.inMemory)
        repository = SwiftDataPainNoteRepository(context: container.mainContext)
    }

    @Test func addUpdateAndCloseNotes() throws {
        let note = try repository.add(PainNoteDraft(muscle: .frontDelts, bodyArea: "  links ", severity: PainSeverity(7), text: "Beim Drücken"))
        #expect(note.severity == 5)
        #expect(note.bodyArea == "links")
        #expect(note.locationName == "Vordere Schulter · links")
        #expect(try repository.activeNotes().count == 1)

        var draft = note.draft
        draft.bodyArea = ""
        draft.severity = PainSeverity(2)
        try repository.update(note, with: draft)
        #expect(note.bodyArea == nil)
        #expect(note.locationName == "Vordere Schulter")

        try repository.setActive(note, false)
        #expect(try repository.activeNotes().isEmpty)
    }

    @Test func noteAffectsExercisesWithItsMuscle() throws {
        let note = try repository.add(PainNoteDraft(muscle: .triceps))
        #expect(note.affects([.chest, .triceps]))
        #expect(!note.affects([.biceps]))
        let area = try repository.add(PainNoteDraft(bodyArea: "Knie"))
        #expect(!area.affects([.quads]))
    }

    @Test func draftNeedsALocation() {
        #expect(!PainNoteDraft().isValid)
        #expect(PainNoteDraft(bodyArea: "Knie").isValid)
        #expect(PainNoteDraft(muscle: .calves).isValid)
    }
}
