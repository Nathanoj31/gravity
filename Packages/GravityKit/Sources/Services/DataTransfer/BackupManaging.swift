import Foundation

/// Datei, die die Oberfläche speichern oder teilen kann.
public struct ExportFile: Sendable, Identifiable {
    public enum Kind: Sendable {
        case json
        case csv
    }

    public let fileName: String
    public let data: Data
    public let kind: Kind

    public var id: String {
        fileName
    }

    public init(fileName: String, data: Data, kind: Kind) {
        self.fileName = fileName
        self.data = data
        self.kind = kind
    }
}

/// Backup, Wiederherstellung und CSV-Export (DA-08).
///
/// Das SettingsFeature kennt nur dieses Protokoll. Die echte Implementierung
/// (`FileBackupManager`) erzeugt der `AppContainer`, Previews und Tests nutzen `PreviewBackupManager`.
@MainActor
public protocol BackupManaging: AnyObject {
    /// Tägliches automatisches Backup in „Dateien › Auf meinem iPhone › Gravity › Backups“.
    var isAutomaticBackupEnabled: Bool { get set }
    var lastAutomaticBackup: Date? { get }
    /// Ordner außerhalb der App (z. B. iCloud Drive), in den automatische Backups zusätzlich gehen.
    var externalFolderName: String? { get }
    /// Fehler beim letzten Kopieren in diesen Ordner.
    var externalFolderError: String? { get }

    /// Vollständiges Backup als JSON.
    func makeBackup() async throws -> ExportFile
    /// Sätze und Körperwerte als CSV für Tabellenprogramme.
    func makeCSVExport() throws -> [ExportFile]
    /// Liest ein Backup und prüft es, ohne etwas zu verändern.
    func inspect(_ data: Data) async throws -> BackupSummary
    /// Ersetzt alle Daten durch das Backup. Vorher wird der aktuelle Stand automatisch gesichert.
    func restore(_ data: Data) async throws -> BackupSummary
    /// Löscht Trainings, Körperwerte und Schmerznotizen; Pläne, Übungen und Einstellungen bleiben.
    /// Vorher wird der aktuelle Stand automatisch gesichert.
    func resetTrainingData() async throws -> TrainingDataResetSummary
    /// Setzt Gravity auf den ersten Start zurück: löscht die ganze Datenbank und alle Einstellungen.
    /// Nur die Backup-Einstellungen (automatisch sichern, Ordner außerhalb der App) bleiben.
    /// Vorher wird der aktuelle Stand automatisch gesichert. Danach muss die App neu starten.
    func resetEverything() async throws
    /// Schreibt ein automatisches Backup, wenn es eingeschaltet und das letzte älter als einen Tag ist.
    func runAutomaticBackupIfDue() async
    /// Wählt den Ordner außerhalb der App und legt dort sofort ein Backup ab.
    func chooseExternalFolder(_ url: URL) async throws
    func removeExternalFolder()
}
