import DataTransfer
import DesignSystem
import Foundation
import OSLog
import Persistence
import SwiftUI

/// Ergebnis des App-Starts: alles bereit oder die Datenbank ließ sich nicht öffnen.
@MainActor
enum AppLaunch {
    case ready(AppContainer)
    case failed(String)

    static func start() -> AppLaunch {
        do {
            return .ready(try AppContainer.open())
        } catch {
            Logger.launch.error("Datenbank konnte nicht geöffnet werden: \(String(describing: error), privacy: .public)")
            return .failed(error.localizedDescription)
        }
    }
}

/// Rettungsbildschirm statt Absturz, wenn die Datenbank nicht startet (F4, 13.12.2026).
///
/// Drei Wege, keiner löscht etwas: erneut versuchen, die Datenbank-Dateien teilen (zum Untersuchen),
/// oder die Dateien beiseitelegen, leer starten und das neueste Backup aus „Backups“ einspielen.
struct DatabaseRescueView: View {
    let message: String
    let onLaunch: (AppLaunch) -> Void

    @State private var isWorking = false
    @State private var errorMessage: String?

    private let backup = DatabaseRescue.newestBackup(in: FileBackupManager.defaultDirectory)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: GravitySpacing.large) {
                Image(systemName: "externaldrive.badge.exclamationmark")
                    .font(.gravity(size: 44, weight: .semibold))
                    .foregroundStyle(GravityColor.Status.warning)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: GravitySpacing.small) {
                    Text("Gravity kann deine Daten gerade nicht öffnen")
                        .font(.gravity(.title2, weight: .bold))
                        .foregroundStyle(GravityColor.textPrimary)
                    Text("Deine Daten sind nicht gelöscht. Versuch es erneut oder starte mit deinem letzten Backup neu.")
                        .font(.gravity(.body))
                        .foregroundStyle(GravityColor.textSecondary)
                    Text(message)
                        .font(.gravity(.footnote))
                        .foregroundStyle(GravityColor.textTertiary)
                        .textSelection(.enabled)
                }
                VStack(spacing: GravitySpacing.medium) {
                    PrimaryActionButton(String(localized: "Erneut versuchen"), systemImage: "arrow.clockwise", isWorking: isWorking) {
                        onLaunch(AppLaunch.start())
                    }
                    if !DatabaseRescue.storeFiles().isEmpty {
                        ShareLink(items: DatabaseRescue.storeFiles()) {
                            Label("Datenbank-Dateien teilen", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                    }
                    PrimaryActionButton(restartTitle, systemImage: "arrow.counterclockwise", isProminent: false, isWorking: isWorking) {
                        restart()
                    }
                }
                Text(restartFootnote)
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            .padding(GravitySpacing.large)
        }
        .background(GravityColor.background.ignoresSafeArea())
        .errorAlert($errorMessage)
    }

    private var restartTitle: String {
        backup == nil ? String(localized: "Leer neu starten") : String(localized: "Mit letztem Backup neu starten")
    }

    private var restartFootnote: String {
        var text = String(localized: "Beim Neustart wandert die alte Datenbank in Dateien › Gravity › Defekte Datenbank und bleibt dort.")
        if let backup {
            text += " " + String(localized: "Eingespielt wird „\(backup.lastPathComponent)“.")
        }
        return text
    }

    private func restart() {
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                let stamp = Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false))
                    .replacingOccurrences(of: ":", with: "-")
                let folder = URL.documentsDirectory.appending(path: "Defekte Datenbank \(stamp)", directoryHint: .isDirectory)
                // Das Backup liegt im Dokumente-Ordner, nicht bei der Datenbank: Es bleibt beim Verschieben unberührt.
                let backupData = try backup.map { try Data(contentsOf: $0) }
                try DatabaseRescue.quarantine(into: folder)
                let container = try AppContainer.open()
                if let backupData {
                    _ = try await container.backups.restore(backupData)
                }
                onLaunch(.ready(container))
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

private extension Logger {
    static let launch = Logger(subsystem: "Gravity", category: "Launch")
}
