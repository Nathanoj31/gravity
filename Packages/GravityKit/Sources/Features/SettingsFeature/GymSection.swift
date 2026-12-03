import DesignSystem
import GymOccupancyService
import LocationService
import SwiftUI

/// Gym-Standort, Check-in-Erinnerung und Auslastung (SE-04, SY-04, SY-05).
struct GymSection: View {
    let checkIn: any CheckInReminding

    @AppStorage(GymSettings.isOccupancyEnabledKey) private var showsOccupancy = true
    @AppStorage(GymSettings.clubIDKey) private var clubID = GymSettings.defaultClubID
    @State private var isReminderOn = false
    @State private var location: GymLocation?
    @State private var isWorking = false
    @State private var errorMessage: String?

    var body: some View {
        Section {
            Toggle("Auslastung im Home-Tab", isOn: $showsOccupancy)
            if showsOccupancy {
                LabeledContent("Club-ID") {
                    TextField(GymSettings.defaultClubID, text: $clubID)
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.numberPad)
                        .monospacedDigit()
                }
            }

            Toggle("Check-in-Erinnerung", isOn: reminderBinding)
                .disabled(isWorking)
            Button {
                Task { await captureLocation() }
            } label: {
                HStack {
                    Label(location == nil ? "Aktuellen Standort als Gym speichern" : "Gym-Standort neu setzen", systemImage: "location")
                    Spacer()
                    if isWorking { ProgressView() }
                }
            }
            .disabled(isWorking)
            if let location {
                LabeledContent("Gespeichert", value: coordinateText(location))
            }
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(GravityColor.warning)
            }
        } header: {
            Text("Gym")
        } footer: {
            Text(
                """
                Die Auslastung kommt von der Website deines Gyms (Standard: Fitness First Ettlingen). \
                Die Erinnerung fragt nur „Training starten?“, sobald du beim Gym ankommst. Ein Training startet nie von selbst. \
                Speichere den Standort am besten direkt im Gym.
                """
            )
        }
        .onAppear {
            isReminderOn = checkIn.isEnabled
            location = checkIn.location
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
            let current = try await checkIn.currentLocation()
            location = current
            if isReminderOn {
                try await checkIn.enable(at: current)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func coordinateText(_ location: GymLocation) -> String {
        let format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(4)).locale(GravityFormat.locale)
        return "\(location.latitude.formatted(format)), \(location.longitude.formatted(format))"
    }
}
