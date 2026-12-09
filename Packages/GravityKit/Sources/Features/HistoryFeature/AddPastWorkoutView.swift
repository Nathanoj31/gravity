import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Womit ein nachgetragenes Training startet: ein Plan-Tag oder ein früheres Training mit seinen Übungen.
public struct PastWorkoutSource: Identifiable, Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        case planDay(UUID)
        case repeatWorkout(UUID)
    }

    public let kind: Kind
    /// z. B. „Push“ bzw. „Pull · 5. Dez.“.
    public let title: String

    public var id: Kind { kind }

    public init(kind: Kind, title: String) {
        self.kind = kind
        self.title = title
    }
}

/// Neues vergangenes Training anlegen (WO-21). Danach öffnet sich der Editor für Übungen und Sätze.
///
/// Mit „Übungen“ übernimmt es Übungen und Sätze eines Plan-Tags oder früheren Trainings, dann bleibt im Editor
/// nur noch das Abhaken (leere Felder füllt das letzte Mal).
public struct AddPastWorkoutView: View {
    private let repository: any WorkoutRepository
    private let sources: [PastWorkoutSource]
    private let onCreated: @MainActor (Workout, PastWorkoutSource.Kind?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var start = Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now
    @State private var durationMinutes = 60
    @State private var errorMessage: String?
    @State private var source: PastWorkoutSource.Kind?

    /// - Parameter sources: Vorlagen zur Auswahl, die wahrscheinlichste zuerst (sie ist vorausgewählt).
    public init(
        repository: any WorkoutRepository,
        sources: [PastWorkoutSource] = [],
        onCreated: @escaping @MainActor (Workout, PastWorkoutSource.Kind?) -> Void
    ) {
        self.repository = repository
        self.sources = sources
        self.onCreated = onCreated
        _source = State(initialValue: sources.first?.kind)
    }

    public var body: some View {
        NavigationStack {
            GravityForm {
                DatePicker("Beginn", selection: $start, in: ...Date.now)
                Stepper(value: $durationMinutes, in: 5...600, step: 5) {
                    LabeledContent("Dauer", value: GravityFormat.duration(TimeInterval(durationMinutes * 60)))
                }
                if !sources.isEmpty {
                    Picker("Übungen", selection: $source) {
                        Text("Leer").tag(PastWorkoutSource.Kind?.none)
                        ForEach(sources) { item in
                            Text(item.title).tag(Optional(item.kind))
                        }
                    }
                }
            }
            .navigationTitle("Training nachtragen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbarItem("Abbrechen") { dismiss() }
                ConfirmToolbarItem("Weiter", systemImage: nil, action: create)
            }
            .errorAlert($errorMessage)
        }
        .gravityFormSheet()
    }

    private func create() {
        do {
            let workout = try repository.createPastWorkout(start: start, end: start.addingTimeInterval(TimeInterval(durationMinutes * 60)))
            dismiss()
            onCreated(workout, source)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
