import DesignSystem
import LocationService
import SwiftUI

/// Gym-Standort per Adresse suchen (Ideenliste 15.12.2026, Punkt 2): Adresse eintippen, Treffer antippen.
struct GymAddressSheet: View {
    let checkIn: any CheckInReminding
    let onPick: (GymLocation) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var address: String
    @State private var results: [GymLocation] = []
    @State private var isSearching = false
    @State private var errorMessage: String?
    @FocusState private var isFocused: Bool

    init(checkIn: any CheckInReminding, initialAddress: String, onPick: @escaping (GymLocation) -> Void) {
        self.checkIn = checkIn
        self.onPick = onPick
        _address = State(initialValue: initialAddress)
    }

    var body: some View {
        NavigationStack {
            GravityForm {
                GravityPanel(footer: "Zum Beispiel „Zehntwiesenstraße 47, Ettlingen“.") {
                    TextField(String(localized: "Straße, Ort"), text: $address)
                        .font(.gravity(.body))
                        .foregroundStyle(GravityColor.textPrimary)
                        .frame(minHeight: PanelMetrics.rowMinHeight)
                        .textContentType(.fullStreetAddress)
                        .submitLabel(.search)
                        .focused($isFocused)
                        .onSubmit { Task { await search() } }
                    PanelButtonRow(title: "Suchen", systemImage: "magnifyingglass", tint: GravityColor.body, isWorking: isSearching) {
                        Task { await search() }
                    }
                    .disabled(address.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if let errorMessage {
                    PanelNote(text: errorMessage, systemImage: "exclamationmark.triangle", color: GravityColor.warning)
                }
                if !results.isEmpty {
                    GravityPanel("Treffer") {
                        ForEach(Array(results.enumerated()), id: \.offset) { _, result in
                            PanelButtonRow(
                                title: result.address ?? address,
                                systemImage: "mappin",
                                tint: GravityColor.body
                            ) {
                                onPick(result)
                                dismiss()
                            }
                        }
                    }
                }
            }
            .navigationTitle(String(localized: "Gym-Adresse"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbarItem { dismiss() }
            }
            .onAppear { isFocused = true }
        }
        .presentationDetents([.medium, .large])
    }

    private func search() async {
        errorMessage = nil
        isSearching = true
        defer { isSearching = false }
        do {
            results = try await checkIn.locations(forAddress: address)
        } catch {
            results = []
            errorMessage = error.localizedDescription
        }
    }
}
