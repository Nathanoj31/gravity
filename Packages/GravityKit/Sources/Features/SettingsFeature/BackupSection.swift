import DataTransfer
import DesignSystem
import SwiftUI
import UniformTypeIdentifiers

/// Datensicherung in den Einstellungen (DA-08): Backup erstellen und einspielen,
/// CSV-Export und das wöchentliche automatische Backup.
struct BackupSection: View {
    let backups: any BackupManaging
    let onRestored: () -> Void

    @State private var exportFiles: [ExportFile] = []
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var pendingRestore: PendingRestore?
    @State private var isWorking = false
    @State private var confirmation: String?
    @State private var errorMessage: String?

    var body: some View {
        Section {
            Button("Backup erstellen", systemImage: "externaldrive.badge.plus") {
                run {
                    let file = try await backups.makeBackup()
                    export([file])
                }
            }
            Button("Als CSV exportieren", systemImage: "tablecells") {
                run {
                    let files = try backups.makeCSVExport()
                    export(files)
                }
            }
            Button("Backup einspielen", systemImage: "arrow.counterclockwise") {
                isImporting = true
            }
            Toggle("Wöchentlich automatisch sichern", isOn: automaticBinding)
        } header: {
            HStack {
                Text("Datensicherung")
                if isWorking {
                    ProgressView().controlSize(.mini)
                }
            }
        } footer: {
            Text(footerText)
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
        } onCancellation: {
            exportFiles = []
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): inspect(url)
            case .failure(let error): errorMessage = error.localizedDescription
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

    private var footerText: String {
        var text = "Das Backup enthält alle Daten und lässt sich wieder einspielen. "
            + "CSV ist zum Auswerten in Numbers oder Excel gedacht."
        if backups.isAutomaticBackupEnabled {
            text += "\n\nAutomatische Backups liegen in Dateien › Auf meinem iPhone › Gravity › Backups; "
                + "die letzten acht bleiben erhalten."
            if let last = backups.lastAutomaticBackup {
                text += " Zuletzt: \(GravityFormat.day(last)), \(GravityFormat.time(last))."
            }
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

    private static func readSecurityScoped(_ url: URL) throws -> Data {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer {
            if isScoped { url.stopAccessingSecurityScopedResource() }
        }
        return try Data(contentsOf: url)
    }
}

/// Geprüftes Backup, das auf die Bestätigung wartet.
private struct PendingRestore {
    let data: Data
    let summary: BackupSummary
}

private extension BackupSummary {
    var confirmationText: String {
        "Backup vom \(GravityFormat.day(createdAt)), \(GravityFormat.time(createdAt)) "
            + "mit \(workoutCount) Trainings, \(setCount) Sätzen, \(exerciseCount) Übungen und "
            + "\(bodyMeasurementCount) Körperwerten.\n\n"
            + "Alle aktuellen Daten in Gravity werden dadurch ersetzt. "
            + "Dein jetziger Stand wird vorher automatisch gesichert."
    }
}
