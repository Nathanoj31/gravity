import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Übung auswählen, z. B. im Training (EX-04): die Bibliothek mit Suche und Filtern, ein Antippen genügt.
public struct ExercisePickerView: View {
    private let repository: any ExerciseRepository
    private let onPick: @MainActor (Exercise) -> Void

    public init(repository: any ExerciseRepository, onPick: @escaping @MainActor (Exercise) -> Void) {
        self.repository = repository
        self.onPick = onPick
    }

    public var body: some View {
        ExerciseLibraryView(repository: repository, mode: .single) { picked in
            if let exercise = picked.first {
                onPick(exercise)
            }
        }
    }
}
