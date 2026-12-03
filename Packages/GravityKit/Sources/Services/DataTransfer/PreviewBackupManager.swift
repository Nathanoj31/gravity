import Foundation
import Observation

/// Attrappe für Previews und Tests: erzeugt kleine Dateien und verändert nichts.
@MainActor
@Observable
public final class PreviewBackupManager: BackupManaging {
    public var isAutomaticBackupEnabled = true
    public private(set) var lastAutomaticBackup: Date?
    public private(set) var restoredCount = 0

    public init(lastAutomaticBackup: Date? = nil) {
        self.lastAutomaticBackup = lastAutomaticBackup
    }

    public func makeBackup() async throws -> ExportFile {
        ExportFile(fileName: "Gravity-Backup", data: try Self.sample.encoded(), kind: .json)
    }

    public func makeCSVExport() throws -> [ExportFile] {
        [ExportFile(fileName: "Gravity-Saetze", data: CSVTable(header: ["Datum"]).data, kind: .csv)]
    }

    public func inspect(_ data: Data) async throws -> BackupSummary {
        try GravityBackup.decode(data).summary
    }

    public func restore(_ data: Data) async throws -> BackupSummary {
        let summary = try GravityBackup.decode(data).summary
        restoredCount += 1
        return summary
    }

    public func runAutomaticBackupIfDue() async {
        lastAutomaticBackup = .now
    }

    private static var sample: GravityBackup {
        GravityBackup(createdAt: .now, appVersion: "Vorschau")
    }
}
