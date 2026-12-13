import DataTransfer
import DesignSystem
import HealthService
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

/// Datensicherung in den Einstellungen (DA-08): Backup erstellen und einspielen,
/// CSV-Export, das tägliche automatische Backup und seine Kopie in einem Ordner außerhalb der App.
/// Ganz unten „Testdaten löschen“ und „App komplett zurücksetzen“, um nach dem Ausprobieren sauber anzufangen.
struct BackupSection: View {
    let backups: any BackupManaging
    let health: HealthSyncManager
    let onRestored: () -> Void

    @State private var exportFiles: [ExportFile] = []
    @State private var isExporting = false
    @State private var picking: PickTarget?
    @State private var pendingRestore: PendingRestore?
    @State private var isConfirmingReset = false
    @State private var isConfirmingFullReset = false
    @State private var isFullResetDone = false
    @State private var isWorking = false
    @State private var confirmation: String?
    @State private var errorMessage: String?

    var body: some View {
        // Status oben, ein großer Knopf, darunter die übrigen Wege (Variante 16A vom 09.12.2026).
        VStack(spacing: GravitySpacing.large) {
            statusCard
            GravityPanel(footer: footerText) {
                PanelButtonRow(
                    title: "Als CSV exportieren",
                    subtitle: "Zum Auswerten in Numbers oder Excel",
                    systemImage: "tablecells.fill",
                    tint: GravityColor.cardio
                ) {
                    run {
                        let files = try backups.makeCSVExport()
                        export(files)
                    }
                }
                PanelToggleRow(
                    title: "Täglich automatisch sichern",
                    systemImage: "clock.arrow.circlepath",
                    tint: GravityColor.body,
                    isOn: automaticBinding
                )
                PanelButtonRow(
                    title: backups.externalFolderName.map { String(localized: "Kopie in „\($0)“") }
                        ?? String(localized: "Kopie außerhalb der App …"),
                    subtitle: externalSubtitle,
                    systemImage: "icloud.and.arrow.up.fill",
                    tint: backups.externalFolderError == nil ? GravityColor.body : GravityColor.Status.warning
                ) {
                    picking = .folder
                }
                if backups.externalFolderName != nil {
                    PanelButtonRow(
                        title: "Ordner nicht mehr nutzen",
                        systemImage: "xmark.circle",
                        tint: GravityColor.textSecondary
                    ) {
                        backups.removeExternalFolder()
                    }
                }
                PanelButtonRow(
                    title: "Backup einspielen …",
                    subtitle: "Ersetzt alle aktuellen Daten",
                    systemImage: "arrow.counterclockwise",
                    tint: GravityColor.Status.alert
                ) {
                    picking = .backup
                }
            }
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
        }
        .disabled(isWorking)
        .fileExporter(
            isPresented: $isExporting,
            documents: exportFiles.map(ExportDocument.init),
            contentType: exportFiles.first?.contentType ?? .json
        ) { result in
            exportFiles = []
            if case .failure(let error) = result {
                errorMessage = error.localizedDescription
            }
        }
        // Ein einziger Dialog für beide Wege: Zwei `fileImporter` an einer View stören sich.
        .fileImporter(
            isPresented: Binding { picking != nil } set: { if !$0 { picking = nil } },
            allowedContentTypes: picking == .folder ? [.folder] : [.json]
        ) { [target = picking] result in
            switch (result, target) {
            case (.success(let url), .folder): chooseFolder(url)
            case (.success(let url), _): inspect(url)
            case (.failure(let error), _): errorMessage = error.localizedDescription
            }
        }
        .confirmationDialog(
            "Backup einspielen?",
            isPresented: Binding { pendingRestore != nil } set: { if !$0 { pendingRestore = nil } },
            titleVisibility: .visible,
            presenting: pendingRestore
        ) { pending in
            Button("Alle Daten ersetzen", role: .destructive) { restore(pending) }
            Button("Abbrechen", role: .cancel) {}
        } message: { pending in
            Text(pending.summary.confirmationText)
        }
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

    private var automaticBinding: Binding<Bool> {
        Binding {
            backups.isAutomaticBackupEnabled
        } set: { isOn in
            backups.isAutomaticBackupEnabled = isOn
            if isOn {
                Task { await backups.runAutomaticBackupIfDue() }
            }
        }
    }

    /// Stand der Sicherung mit „Jetzt sichern“ als Hauptaktion.
    private var statusCard: some View {
        let last = backups.lastAutomaticBackup
        return VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            HStack(alignment: .top, spacing: GravitySpacing.small) {
                Image(systemName: last == nil ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                    .font(.gravity(.title2))
                    .foregroundStyle(last == nil ? GravityColor.Status.warning : GravityColor.Status.success)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(last.map { String(localized: "Gesichert \($0.formatted(.relative(presentation: .named)))") }
                        ?? String(localized: "Noch keine automatische Sicherung"))
                        .font(.gravity(.headline))
                        .foregroundStyle(GravityColor.textPrimary)
                    Text(statusDetail(last))
                        .font(.gravity(.subheadline))
                        .foregroundStyle(GravityColor.textSecondary)
                }
                Spacer(minLength: 0)
            }
            PrimaryActionButton(String(localized: "Jetzt sichern"), systemImage: "externaldrive.fill.badge.plus", isWorking: isWorking) {
                run {
                    let file = try await backups.makeBackup()
                    export([file])
                }
            }
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelSurface()
        .accessibilityElement(children: .contain)
    }

    /// Ohne Ordner der Grund, einen zu wählen; mit Ordner ein Fehler oder die Bestätigung.
    private var externalSubtitle: String {
        if let error = backups.externalFolderError {
            return String(localized: "Letzte Kopie fehlgeschlagen: \(error)")
        }
        return backups.externalFolderName == nil
            ? String(localized: "z. B. iCloud Drive – bleibt erhalten, auch wenn die App gelöscht wird")
            : String(localized: "Jedes automatische Backup landet auch dort")
    }

    private func statusDetail(_ last: Date?) -> String {
        let schedule = backups.isAutomaticBackupEnabled
            ? String(localized: "Automatisch jeden Tag")
            : String(localized: "Automatische Sicherung ist aus")
        guard let last else { return schedule }
        return "\(schedule) · \(GravityFormat.day(last)), \(GravityFormat.time(last))"
    }

    private var footerText: String {
        var text = "Gravity speichert auf diesem iPhone. Das Backup enthält alle Daten und lässt sich wieder einspielen."
        if backups.isAutomaticBackupEnabled {
            text += " Automatische Backups liegen in Dateien › Auf meinem iPhone › Gravity › Backups; "
                + "die letzten 14 bleiben erhalten. Dieser Ordner verschwindet mit der App, "
                + "darum lohnt sich eine Kopie in iCloud Drive."
        }
        return text
    }

    // MARK: Abläufe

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

    private func export(_ files: [ExportFile]) {
        exportFiles = files
        isExporting = !files.isEmpty
    }

    private func chooseFolder(_ url: URL) {
        run {
            try await backups.chooseExternalFolder(url)
            confirmation = "Ab jetzt landet jedes automatische Backup auch in „\(url.lastPathComponent)“. "
                + "Das erste liegt schon dort."
        }
    }

    private func inspect(_ url: URL) {
        run {
            let data = try Self.readSecurityScoped(url)
            let summary = try await backups.inspect(data)
            pendingRestore = PendingRestore(data: data, summary: summary)
        }
    }

    private func restore(_ pending: PendingRestore) {
        run {
            let summary = try await backups.restore(pending.data)
            onRestored()
            confirmation = "Backup vom \(GravityFormat.day(summary.createdAt)) eingespielt. "
                + "Dein vorheriger Stand liegt als Sicherheitskopie im Ordner Backups."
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

    private static func readSecurityScoped(_ url: URL) throws -> Data {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer {
            if isScoped { url.stopAccessingSecurityScopedResource() }
        }
        return try Data(contentsOf: url)
    }
}

/// Was der Datei-Dialog gerade auswählt.
private enum PickTarget {
    case backup
    case folder
}

/// Geprüftes Backup, das auf die Bestätigung wartet.
private struct PendingRestore {
    let data: Data
    let summary: BackupSummary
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

private extension BackupSummary {
    var confirmationText: String {
        "Backup vom \(GravityFormat.day(createdAt)), \(GravityFormat.time(createdAt)) "
            + "mit \(GravityFormat.count(workoutCount, "Training", "Trainings")), "
            + "\(GravityFormat.count(setCount, "Satz", "Sätzen")), "
            + "\(GravityFormat.count(exerciseCount, "Übung", "Übungen")) und "
            + "\(GravityFormat.count(bodyMeasurementCount, "Körperwert", "Körperwerten")).\n\n"
            + "Alle aktuellen Daten in Gravity werden dadurch ersetzt. "
            + "Dein jetziger Stand wird vorher automatisch gesichert."
    }
}
