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
        Button {
            isChoosingRange = true
        } label: {
            HStack {
                Label("Aus Apple Health importieren", systemImage: "square.and.arrow.down")
                Spacer()
                if isImporting { ProgressView() }
            }
        }
        .disabled(isImporting)
        .confirmationDialog("Was soll importiert werden?", isPresented: $isChoosingRange, titleVisibility: .visible) {
            Button("Letzte 12 Monate") { start(monthsBack: 12) }
            Button("Alles") { start(monthsBack: nil) }
        } message: {
            Text("Trainings anderer Apps (z. B. der Apple Watch) und Körpergewicht. Doppelte Einträge entstehen nicht.")
        }
        if let resultText {
            Text(resultText)
                .font(.footnote)
                .foregroundStyle(GravityColor.textSecondary)
        }
        if let errorText {
            Label(errorText, systemImage: "exclamationmark.triangle")
                .font(.footnote)
                .foregroundStyle(GravityColor.warning)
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
        if result.workouts == 0 && result.bodyWeights == 0 {
            return String(localized: "Nichts Neues gefunden.")
        }
        return String(localized: "\(result.workouts) Trainings und \(result.bodyWeights) Gewichtswerte übernommen.")
    }
}
