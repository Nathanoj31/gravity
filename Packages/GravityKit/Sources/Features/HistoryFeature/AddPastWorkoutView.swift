import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Neues vergangenes Training anlegen (WO-21). Danach öffnet sich der Editor für Übungen und Sätze.
public struct AddPastWorkoutView: View {
    private let repository: any WorkoutRepository
    private let onCreated: @MainActor (Workout) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var start = Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now
    @State private var durationMinutes = 60
    @State private var errorMessage: String?

    public init(repository: any WorkoutRepository, onCreated: @escaping @MainActor (Workout) -> Void) {
        self.repository = repository
        self.onCreated = onCreated
    }

    public var body: some View {
        NavigationStack {
            Form {
                DatePicker("Beginn", selection: $start, in: ...Date.now)
                Stepper(value: $durationMinutes, in: 5...600, step: 5) {
                    LabeledContent("Dauer", value: GravityFormat.duration(TimeInterval(durationMinutes * 60)))
                }
            }
            .scrollContentBackground(.hidden)
            .background(GravityColor.background)
            .navigationTitle("Training nachtragen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Weiter", action: create)
                }
            }
            .errorAlert($errorMessage)
        }
        .presentationDetents([.medium])
        .gravityTheme()
    }

    private func create() {
        do {
            let workout = try repository.createPastWorkout(start: start, end: start.addingTimeInterval(TimeInterval(durationMinutes * 60)))
            dismiss()
            onCreated(workout)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
