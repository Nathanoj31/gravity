import DesignSystem
import HealthService
import SwiftUI

/// Import vergangener Trainings und Körpergewichte aus Apple Health (DA-06, DA-07).
/// Wiederholen ist gefahrlos: Bereits übernommene Einträge werden übersprungen.
struct HealthImportButton: View {
    let health: HealthSyncManager

    @State private var isChoosingRange = false
    @State private var isImporting = false
    @State private var resultText: String?
    @State private var errorText: String?

    var body: some View {
        PanelButtonRow(
            title: "Aus Apple Health importieren",
            subtitle: "Trainings anderer Apps und Körpergewicht",
            systemImage: "square.and.arrow.down.fill",
            tint: GravityColor.body,
            isWorking: isImporting
        ) {
            isChoosingRange = true
        }
        .confirmationDialog("Was soll importiert werden?", isPresented: $isChoosingRange, titleVisibility: .visible) {
            Button("Letzte 12 Monate") { start(monthsBack: 12) }
            Button("Alles") { start(monthsBack: nil) }
        } message: {
            Text("Trainings anderer Apps (z. B. der Apple Watch) und Körpergewicht. Doppelte Einträge entstehen nicht.")
        }
        if let resultText {
            PanelNote(text: resultText, systemImage: "checkmark.circle")
        }
        if let errorText {
            PanelNote(text: errorText, systemImage: "exclamationmark.triangle", color: GravityColor.warning)
        }
    }

    private func start(monthsBack: Int?) {
        let since = monthsBack.flatMap { Calendar.current.date(byAdding: .month, value: -$0, to: .now) } ?? .distantPast
        isImporting = true
        resultText = nil
        errorText = nil
        Task {
            defer { isImporting = false }
            do {
                let result = try await health.importHistory(since: since)
                resultText = Self.describe(result)
            } catch {
                errorText = error.localizedDescription
            }
        }
    }

    static func describe(_ result: HealthImportResult) -> String {
        var text: String
        if result.workouts == 0 && result.bodyWeights == 0 {
            text = String(localized: "Nichts Neues gefunden.")
        } else {
            let workouts = GravityFormat.count(result.workouts, String(localized: "Training"), String(localized: "Trainings"))
            let weights = GravityFormat.count(result.bodyWeights, String(localized: "Gewichtswert"), String(localized: "Gewichtswerte"))
            text = String(localized: "\(workouts) und \(weights) übernommen.")
        }
        if result.duplicates > 0 {
            let duplicates = GravityFormat.count(result.duplicates, String(localized: "Training"), String(localized: "Trainings"))
            text += " " + String(localized: "\(duplicates) liefen zeitgleich zu Gravity und zählen nicht doppelt.")
        }
        return text
    }
}
