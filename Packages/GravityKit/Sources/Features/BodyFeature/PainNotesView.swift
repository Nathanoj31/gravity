import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Schmerz- und Verletzungsnotizen (BO-06). Aktive Notizen erscheinen im Training bei betroffenen Übungen.
struct PainNotesView: View {
    let repository: any PainNoteRepository

    @Query(GravityQueries.activePainNotes) private var active: [PainNote]
    @Query(GravityQueries.closedPainNotes) private var closed: [PainNote]
    @State private var editing: PainNoteEditing?
    @State private var errorMessage: String?

    var body: some View {
        GravityScreen("Schmerznotizen") {
            if active.isEmpty && closed.isEmpty {
                ContentUnavailableView(
                    "Keine Schmerznotizen",
                    systemImage: "bandage",
                    description: Text("Notiere Schmerzen oder Verletzungen. Aktive Notizen erscheinen im Training bei Übungen für diesen Muskel.")
                )
                .padding(.top, GravitySpacing.xLarge)
            }
            if !active.isEmpty {
                section("Aktiv", notes: active)
            }
            if !closed.isEmpty {
                section("Abgeschlossen", notes: closed)
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Neue Notiz", systemImage: "plus") { editing = PainNoteEditing(note: nil) }
            }
        }
        .sheet(item: $editing) { editing in
            PainNoteEditor(draft: editing.note?.draft ?? PainNoteDraft(), isNew: editing.note == nil) { draft in
                save(draft, to: editing.note)
            }
        }
        .errorAlert($errorMessage)
    }

    private func section(_ title: String, notes: [PainNote]) -> some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SectionHeader(title)
            ForEach(notes) { note in
                PainNoteRow(note: note)
                    .onTapGesture { editing = PainNoteEditing(note: note) }
                    .contextMenu {
                        Button(
                            note.isActive ? "Abschließen" : "Wieder aktiv",
                            systemImage: note.isActive ? "checkmark.circle" : "arrow.uturn.backward"
                        ) {
                            perform { try repository.setActive(note, !note.isActive) }
                        }
                        Button("Löschen", systemImage: "trash", role: .destructive) {
                            perform { try repository.delete(note) }
                        }
                    }
            }
        }
    }

    private func save(_ draft: PainNoteDraft, to note: PainNote?) {
        perform {
            if let note {
                try repository.update(note, with: draft)
            } else {
                try repository.add(draft)
            }
        }
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Bearbeitete Notiz für das Sheet; `nil` legt eine neue an.
struct PainNoteEditing: Identifiable {
    let id = UUID()
    let note: PainNote?
}

/// Eine Notiz als Karte: Stelle, Stärke, Datum und Text.
struct PainNoteRow: View {
    let note: PainNote

    var body: some View {
        HStack(alignment: .top, spacing: GravitySpacing.small) {
            Image(systemName: "bandage.fill")
                .foregroundStyle(note.isActive ? GravityColor.warning : GravityColor.textTertiary)
            VStack(alignment: .leading, spacing: 4) {
                Text(note.locationName)
                    .font(.subheadline.weight(.semibold))
                Text("Stärke \(note.severity)/5 · seit \(GravityFormat.day(note.date))")
                    .font(.caption)
                    .foregroundStyle(GravityColor.textSecondary)
                if !note.text.isEmpty {
                    Text(note.text)
                        .font(.footnote)
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Formular für eine Schmerznotiz.
struct PainNoteEditor: View {
    @State private var draft: PainNoteDraft
    let isNew: Bool
    let onSave: (PainNoteDraft) -> Void
    @Environment(\.dismiss) private var dismiss

    init(draft: PainNoteDraft, isNew: Bool, onSave: @escaping (PainNoteDraft) -> Void) {
        _draft = State(initialValue: draft)
        self.isNew = isNew
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Muskel", selection: $draft.muscle) {
                        Text("Kein Muskel").tag(MuscleGroup?.none)
                        ForEach(MuscleGroup.allCases, id: \.self) { muscle in
                            Text(muscle.displayName).tag(MuscleGroup?.some(muscle))
                        }
                    }
                    TextField("Körperstelle, z. B. Knie links", text: $draft.bodyArea)
                } header: {
                    Text("Wo?")
                } footer: {
                    Text("Mit Muskel erscheint die Notiz im Training bei allen Übungen für diesen Muskel.")
                }
                Section("Stärke") {
                    Picker("Stärke", selection: severity) {
                        ForEach(PainSeverity.range, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section("Notiz") {
                    TextField("Was tut weh, wobei?", text: $draft.text, axis: .vertical)
                        .lineLimit(2...6)
                    DatePicker("Seit", selection: $draft.date, in: ...Date.now, displayedComponents: .date)
                }
            }
            .scrollContentBackground(.hidden)
            .background(GravityColor.background)
            .navigationTitle(isNew ? "Neue Notiz" : "Notiz")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        onSave(draft)
                        dismiss()
                    }
                    .disabled(!draft.isValid)
                }
            }
        }
        .gravityTheme()
    }

    private var severity: Binding<Int> {
        Binding { draft.severity.value } set: { draft.severity = PainSeverity($0) }
    }
}
