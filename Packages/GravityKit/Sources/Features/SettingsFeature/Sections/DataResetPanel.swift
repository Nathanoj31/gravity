import DataTransfer
import DesignSystem
import HealthService
import SwiftUI
import UserNotifications

/// Unterste Gruppe der Datensicherung: „Testdaten löschen“ und „App komplett zurücksetzen“,
/// um nach dem Ausprobieren sauber anzufangen. Beide legen vorher ein Backup an.
struct DataResetPanel: View {
    let backups: any BackupManaging
    let health: HealthSyncManager
    let onRestored: () -> Void

    @State private var isConfirmingReset = false
    @State private var isConfirmingFullReset = false
    @State private var isFullResetDone = false
    @State private var isWorking = false
    @State private var confirmation: String?
    @State private var errorMessage: String?

    var body: some View {
        GravityPanel(footer: resetFooter) {
            PanelButtonRow(
                title: "Testdaten löschen …",
                subtitle: "Trainings und Messwerte – Pläne, Übungen und Einstellungen bleiben",
                systemImage: "trash",
                tint: GravityColor.Status.alert
            ) {
                isConfirmingReset = true
            }
            PanelButtonRow(
                title: "App komplett zurücksetzen …",
                subtitle: "Alles inklusive Pläne, Ziele und Einstellungen, wie beim ersten Start",
                systemImage: "arrow.counterclockwise.circle",
                tint: GravityColor.Status.alert
            ) {
                isConfirmingFullReset = true
            }
        }
        .disabled(isWorking)
        .confirmationDialog("Testdaten löschen?", isPresented: $isConfirmingReset, titleVisibility: .visible) {
            if health.isEnabled {
                Button("In Gravity und Apple Health löschen", role: .destructive) { resetTrainingData(inHealth: true) }
            }
            Button(health.isEnabled ? "Nur in Gravity löschen" : "Löschen", role: .destructive) {
                resetTrainingData(inHealth: false)
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text(resetMessage)
        }
        .confirmationDialog("App komplett zurücksetzen?", isPresented: $isConfirmingFullReset, titleVisibility: .visible) {
            if health.isEnabled {
                Button("Alles löschen, auch in Apple Health", role: .destructive) { resetEverything(inHealth: true) }
            }
            Button(health.isEnabled ? "Alles löschen, Health nicht anfassen" : "Alles löschen", role: .destructive) {
                resetEverything(inHealth: false)
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text(fullResetMessage)
        }
        .alert("Gravity ist zurückgesetzt", isPresented: $isFullResetDone) {
            // Viele Teile der App halten Einstellungen im Speicher: Ein Neustart lädt alles frisch.
            Button("App schließen") { exit(0) }
        } message: {
            Text("Gravity schließt sich jetzt. Öffne die App danach neu: Das Intro startet, "
                + "und du kannst Apple Health wieder verbinden und deine Daten importieren.")
        }
        .interactiveDismissDisabled(isFullResetDone)
        .alert(
            "Erledigt",
            isPresented: Binding { confirmation != nil } set: { if !$0 { confirmation = nil } }
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(confirmation ?? "")
        }
        .errorAlert($errorMessage)
    }

    private func run(_ work: @escaping @MainActor () async throws -> Void) {
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                try await work()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func resetTrainingData(inHealth: Bool) {
        run {
            let summary = try await backups.resetTrainingData()
            onRestored()
            var text = summary.confirmationText
            if health.isEnabled {
                let deleted = try await health.resetAfterDataReset(deletingGravityData: inHealth)
                if inHealth {
                    text += " In Apple Health wurden \(GravityFormat.count(deleted, "Eintrag", "Einträge")) von Gravity gelöscht."
                }
            }
            confirmation = text
        }
    }

    private func resetEverything(inHealth: Bool) {
        run {
            // Zuerst Health: Danach kennt Gravity den Abgleich nicht mehr.
            if inHealth, health.isEnabled {
                _ = try await health.deleteGravityData()
            }
            try await backups.resetEverything()
            let center = UNUserNotificationCenter.current()
            center.removeAllPendingNotificationRequests()
            center.removeAllDeliveredNotifications()
            onRestored()
            isFullResetDone = true
        }
    }

    private var fullResetMessage: String {
        var text = "Löscht alle Trainings, Pläne, Vorlagen, eigenen Übungen, Ziele, Körperwerte, Erinnerungen "
            + "und Einstellungen. Gravity startet danach wie beim ersten Mal, mit Intro und Grundübungen. "
            + "Vorher legt Gravity ein Backup im Ordner Backups an; die automatische Sicherung bleibt eingerichtet."
        if health.isEnabled {
            text += "\n\n„Auch in Apple Health“ löscht zusätzlich alles, was Gravity nach Health geschrieben hat. "
                + "Daten anderer Apps bleiben und lassen sich danach wieder importieren."
        }
        return text
    }

    private var resetMessage: String {
        var text = "Alle Trainings (auch GtG und Zuhause), Körperwerte und Schmerznotizen werden gelöscht. "
            + "Abzeichen, Serien und Bestleistungen fangen bei null an, Ziele gelten wieder als offen. "
            + "Pläne, Übungen, Scheiben, Erinnerungen und Einstellungen bleiben. "
            + "Vorher legt Gravity ein Backup im Ordner Backups an."
        if health.isEnabled {
            text += "\n\n„Auch in Apple Health“ löscht zusätzlich alles, was Gravity nach Health geschrieben hat. "
                + "Daten anderer Apps, z. B. der Apple Watch oder einer Waage, bleiben."
        }
        return text
    }

    private var resetFooter: String {
        "Für den Neustart nach dem Ausprobieren. Aus Health importierte Trainings kommen nur zurück, "
            + "wenn du sie erneut importierst."
    }
}

private extension TrainingDataResetSummary {
    var confirmationText: String {
        "Gelöscht: \(GravityFormat.count(workoutCount, "Training", "Trainings")) mit "
            + "\(GravityFormat.count(setCount, "Satz", "Sätzen")), "
            + "\(GravityFormat.count(measurementCount, "Körperwert", "Körperwerte")) und "
            + "\(GravityFormat.count(painNoteCount, "Schmerznotiz", "Schmerznotizen")). "
            + "Das Backup davor liegt im Ordner Backups."
    }
}
