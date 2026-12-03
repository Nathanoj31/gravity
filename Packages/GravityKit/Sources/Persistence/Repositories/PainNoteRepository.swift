import Domain
import Foundation
import SwiftData

/// Eingaben einer Schmerz- oder Verletzungsnotiz (BO-06).
public struct PainNoteDraft: Hashable, Sendable {
    public var date: Date
    public var muscle: MuscleGroup?
    /// Freitext für Körperstellen ohne Muskelgruppe, z. B. „Knie links“.
    public var bodyArea: String
    public var severity: PainSeverity
    public var text: String

    public init(
        date: Date = .now,
        muscle: MuscleGroup? = nil,
        bodyArea: String = "",
        severity: PainSeverity = PainSeverity(2),
        text: String = ""
    ) {
        self.date = date
        self.muscle = muscle
        self.bodyArea = bodyArea
        self.severity = severity
        self.text = text
    }

    /// Eine Notiz braucht eine Körperstelle: Muskel oder Freitext.
    public var isValid: Bool {
        muscle != nil || !bodyArea.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// Schmerz- und Verletzungsnotizen (BO-06).
@MainActor
public protocol PainNoteRepository: AnyObject {
    @discardableResult
    func add(_ draft: PainNoteDraft) throws -> PainNote
    func update(_ note: PainNote, with draft: PainNoteDraft) throws
    /// Aktiv = erscheint bei betroffenen Übungen; abgeschlossen = nur noch im Verlauf.
    func setActive(_ note: PainNote, _ isActive: Bool) throws
    func delete(_ note: PainNote) throws
    /// Aktive Notizen, neueste zuerst.
    func activeNotes() throws -> [PainNote]
}

@MainActor
public final class SwiftDataPainNoteRepository: PainNoteRepository {
    private let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    @discardableResult
    public func add(_ draft: PainNoteDraft) throws -> PainNote {
        let note = PainNote(text: "", severity: draft.severity)
        context.insert(note)
        apply(draft, to: note)
        try context.save()
        return note
    }

    public func update(_ note: PainNote, with draft: PainNoteDraft) throws {
        apply(draft, to: note)
        try context.save()
    }

    public func setActive(_ note: PainNote, _ isActive: Bool) throws {
        note.isActive = isActive
        try context.save()
    }

    public func delete(_ note: PainNote) throws {
        context.delete(note)
        try context.save()
    }

    public func activeNotes() throws -> [PainNote] {
        try context.fetch(GravityQueries.activePainNotes)
    }

    private func apply(_ draft: PainNoteDraft, to note: PainNote) {
        let area = draft.bodyArea.trimmingCharacters(in: .whitespacesAndNewlines)
        note.date = draft.date
        note.muscle = draft.muscle
        note.bodyArea = area.isEmpty ? nil : area
        note.severity = draft.severity.value
        note.text = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

public extension PainNote {
    var draft: PainNoteDraft {
        PainNoteDraft(date: date, muscle: muscle, bodyArea: bodyArea ?? "", severity: PainSeverity(severity), text: text)
    }

    /// Anzeigename der Körperstelle: Muskel, Freitext oder beides.
    var locationName: String {
        switch (muscle?.displayName, bodyArea) {
        case let (muscle?, area?) where !area.isEmpty: "\(muscle) · \(area)"
        case let (muscle?, _): muscle
        case let (nil, area?): area
        case (nil, nil): "Ohne Körperstelle"
        }
    }

    /// Ob die Notiz eine Übung mit diesen Muskeln betrifft (BO-06, WO-18).
    func affects(_ muscles: Set<MuscleGroup>) -> Bool {
        guard let muscle else { return false }
        return muscles.contains(muscle)
    }
}
