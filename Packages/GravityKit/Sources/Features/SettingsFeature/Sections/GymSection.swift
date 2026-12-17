import DesignSystem
import GymOccupancyService
import LocationService
import SwiftUI

/// Gym-Standort, Check-in-Erinnerung und Auslastung (SE-04, SY-04, SY-05).
struct GymSection: View {
    let checkIn: any CheckInReminding

    @AppStorage(GymSettings.isOccupancyEnabledKey) private var showsOccupancy = true
    @AppStorage(GymSettings.clubIDKey) private var clubID = GymSettings.defaultClubID
    @AppStorage(GymSettings.clubSlugKey) private var clubSlug = GymSettings.defaultClubSlug
    @State private var isReminderOn = false
    @State private var location: GymLocation?
    @State private var isWorking = false
    @State private var errorMessage: String?
    @State private var isEnteringAddress = false
    @State private var checksExactPosition = true
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        GravityPanel(
            footer: """
            Auslastung und Öffnungszeiten kommen von der Website deines Gyms (Standard: Fitness First Ettlingen). \
            Die Erinnerung fragt nur „Training starten?“, sobald du beim Gym ankommst. Ein Training startet nie von selbst. \
            Speichere den Standort direkt im Gym oder gib die Adresse ein.
            """
        ) {
            PanelToggleRow(
                title: "Auslastung im Home-Tab",
                systemImage: "chart.bar.fill",
                tint: GravityColor.occupancy,
                isOn: $showsOccupancy
            )
            if showsOccupancy {
                PanelItem("Club-ID", systemImage: "number", tint: GravityColor.occupancy) {
                    TextField(GymSettings.defaultClubID, text: $clubID)
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.numberPad)
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.textSecondary)
                        .frame(maxWidth: 140)
                }
            }
            // Öffnungszeiten und Feiertage kommen von fitnessfirst.de/clubs/<Club-Seite>.
            PanelItem("Club-Seite", subtitle: "Für die Öffnungszeiten", systemImage: "clock", tint: GravityColor.occupancy) {
                TextField(GymSettings.defaultClubSlug, text: $clubSlug)
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundStyle(GravityColor.textSecondary)
                    .frame(maxWidth: 140)
            }
            PanelToggleRow(
                title: "Check-in-Erinnerung",
                subtitle: "Mitteilung, wenn du beim Gym ankommst",
                systemImage: "bell.badge.fill",
                tint: GravityColor.warning,
                isOn: reminderBinding
            )
            .disabled(isWorking)
            if isReminderOn && !checksExactPosition {
                // Ohne „Immer“ meldet iOS die Region nach grober Position, z. B. an der Uni statt im Gym.
                PanelButtonRow(
                    title: "Standort auf „Immer“ stellen",
                    subtitle: "Dann prüft Gravity bei Ankunft die genaue Position und meldet sich nur im Gym.",
                    systemImage: "location.circle",
                    tint: GravityColor.warning
                ) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
            PanelButtonRow(
                title: location == nil ? "Standort als Gym speichern" : "Gym-Standort neu setzen",
                subtitle: location.map { "Gespeichert: \($0.address ?? coordinateText($0))" },
                systemImage: "location.fill",
                tint: GravityColor.body,
                isWorking: isWorking
            ) {
                Task { await captureLocation() }
            }
            PanelButtonRow(
                title: "Adresse eingeben",
                subtitle: "Statt des aktuellen Standorts",
                systemImage: "mappin.and.ellipse",
                tint: GravityColor.body
            ) {
                isEnteringAddress = true
            }
            .disabled(isWorking)
            if let errorMessage {
                PanelNote(text: errorMessage, systemImage: "exclamationmark.triangle", color: GravityColor.warning)
            }
        }
        .onAppear {
            isReminderOn = checkIn.isEnabled
            location = checkIn.location
            checksExactPosition = checkIn.checksExactPosition
        }
        .onChange(of: scenePhase) { _, phase in
            // Zurück aus den iOS-Einstellungen: neue Standortfreigabe übernehmen.
            if phase == .active { checksExactPosition = checkIn.checksExactPosition }
        }
        .sheet(isPresented: $isEnteringAddress) {
            GymAddressSheet(checkIn: checkIn, initialAddress: location?.address ?? "") { picked in
                Task { await apply(picked) }
            }
        }
    }

    private var reminderBinding: Binding<Bool> {
        Binding {
            isReminderOn
        } set: { isOn in
            Task { await setReminder(isOn) }
        }
    }

    private func setReminder(_ isOn: Bool) async {
        errorMessage = nil
        guard isOn else {
            checkIn.disable()
            isReminderOn = false
            return
        }
        isWorking = true
        defer { isWorking = false }
        do {
            let target: GymLocation
            if let location {
                target = location
            } else {
                target = try await checkIn.currentLocation()
            }
            try await checkIn.enable(at: target)
            location = target
            isReminderOn = true
            checksExactPosition = checkIn.checksExactPosition
        } catch {
            errorMessage = error.localizedDescription
            isReminderOn = checkIn.isEnabled
        }
    }

    private func captureLocation() async {
        errorMessage = nil
        isWorking = true
        defer { isWorking = false }
        do {
            try await use(checkIn.currentLocation())
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Speichert den neuen Standort; bei eingeschalteter Erinnerung gilt sie sofort für ihn.
    private func use(_ newLocation: GymLocation) async throws {
        checkIn.save(newLocation)
        location = newLocation
        if isReminderOn {
            try await checkIn.enable(at: newLocation)
        }
    }

    private func apply(_ newLocation: GymLocation) async {
        errorMessage = nil
        do {
            try await use(newLocation)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func coordinateText(_ location: GymLocation) -> String {
        let format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(4)).locale(GravityFormat.locale)
        return "\(location.latitude.formatted(format)), \(location.longitude.formatted(format))"
    }
}
