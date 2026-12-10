import Domain
import Foundation
import Observation
import OSLog
import SwiftData

/// Echte Implementierung von `BackupManaging` auf Basis der SwiftData-Datenbank.
///
/// Automatische und Sicherheits-Backups landen im Dokumente-Ordner der App unter `Backups/`.
/// Dank `UIFileSharingEnabled` erscheint der Ordner in der Dateien-App und wird beim
/// iPhone-Backup mitgesichert.
@MainActor
@Observable
public final class FileBackupManager: BackupManaging {
    public static let automaticInterval: TimeInterval = 7 * 24 * 60 * 60
    public static let keptAutomaticBackups = 8

    public var isAutomaticBackupEnabled: Bool {
        didSet { defaults.set(isAutomaticBackupEnabled, forKey: Keys.isEnabled) }
    }

    public private(set) var lastAutomaticBackup: Date? {
        didSet { defaults.set(lastAutomaticBackup, forKey: Keys.lastBackup) }
    }

    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private let appVersion: String
    @ObservationIgnored private let directory: URL
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let isWorkoutActive: @MainActor () -> Bool
    @ObservationIgnored private let now: @MainActor () -> Date

    private enum Keys {
        static let isEnabled = "backup.automatic.enabled"
        static let lastBackup = "backup.automatic.last"
    }

    /// - Parameters:
    ///   - directory: Zielordner für automatische und Sicherheits-Backups.
    ///   - isWorkoutActive: Während eines Trainings ist das Wiederherstellen gesperrt.
    public init(
        context: ModelContext,
        appVersion: String,
        directory: URL = FileBackupManager.defaultDirectory,
        defaults: UserDefaults = .standard,
        isWorkoutActive: @escaping @MainActor () -> Bool,
        now: @escaping @MainActor () -> Date = { .now }
    ) {
        self.context = context
        self.appVersion = appVersion
        self.directory = directory
        self.defaults = defaults
        self.isWorkoutActive = isWorkoutActive
        self.now = now
        isAutomaticBackupEnabled = defaults.object(forKey: Keys.isEnabled) as? Bool ?? true
        lastAutomaticBackup = defaults.object(forKey: Keys.lastBackup) as? Date
    }

    nonisolated public static var defaultDirectory: URL {
        URL.documentsDirectory.appending(path: "Backups", directoryHint: .isDirectory)
    }

    // MARK: Export

    public func makeBackup() async throws -> ExportFile {
        let data = try await encodedSnapshot()
        return ExportFile(fileName: "Gravity-Backup-\(Self.stamp(now()))", data: data, kind: .json)
    }

    public func makeCSVExport() throws -> [ExportFile] {
        let day = Self.stamp(now())
        let sets = try CSVExport.sets(in: context)
        let body = try CSVExport.bodyMeasurements(in: context)
        return [
            ExportFile(fileName: "Gravity-Saetze-\(day)", data: sets.data, kind: .csv),
            ExportFile(fileName: "Gravity-Koerper-\(day)", data: body.data, kind: .csv),
        ]
    }

    // MARK: Wiederherstellen

    public func inspect(_ data: Data) async throws -> BackupSummary {
        try await Self.decode(data).summary
    }

    public func restore(_ data: Data) async throws -> BackupSummary {
        let backup = try await Self.decode(data)
        guard !isWorkoutActive() else { throw BackupError.workoutRunning }

        // Sicherheitsnetz: aktueller Stand, bevor er ersetzt wird.
        let current = try await encodedSnapshot()
        try write(current, named: "Vor-Wiederherstellung-\(Self.stamp(now(), withTime: true))")
        try backup.restore(into: context)
        if let goals = backup.goals {
            defaults.set(TrainingGoals(goals).rawValue, forKey: TrainingGoals.storageKey)
        }
        return backup.summary
    }

    // MARK: Automatisch

    public func runAutomaticBackupIfDue() async {
        guard isAutomaticBackupEnabled else { return }
        let date = now()
        if let lastAutomaticBackup, date.timeIntervalSince(lastAutomaticBackup) < Self.automaticInterval { return }
        do {
            let data = try await encodedSnapshot()
            try write(data, named: "\(Self.automaticPrefix)\(Self.stamp(date, withTime: true))")
            lastAutomaticBackup = date
            try pruneAutomaticBackups()
        } catch {
            Logger.dataTransfer.error("Automatisches Backup fehlgeschlagen: \(String(describing: error), privacy: .public)")
        }
    }

    // MARK: Hilfen

    private static let automaticPrefix = "Gravity-Auto-"

    /// Liest die Datenbank auf dem Main Actor und kodiert das JSON im Hintergrund.
    private func encodedSnapshot() async throws -> Data {
        let backup = try GravityBackup.snapshot(of: context, createdAt: now(), appVersion: appVersion, defaults: defaults)
        return try await Task.detached(priority: .userInitiated) { try backup.encoded() }.value
    }

    private static func decode(_ data: Data) async throws -> GravityBackup {
        try await Task.detached(priority: .userInitiated) { try GravityBackup.decode(data) }.value
    }

    private func write(_ data: Data, named name: String) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: directory.appending(path: "\(name).json"), options: .atomic)
    }

    /// Behält die neuesten automatischen Backups; Sicherheits-Backups bleiben unangetastet.
    private func pruneAutomaticBackups() throws {
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix(Self.automaticPrefix) }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
        for file in files.dropFirst(Self.keptAutomaticBackups) {
            try FileManager.default.removeItem(at: file)
        }
    }

    private static func stamp(_ date: Date, withTime: Bool = false) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = withTime ? "yyyy-MM-dd-HHmm" : "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}

extension Logger {
    static let dataTransfer = Logger(subsystem: "Gravity", category: "DataTransfer")
}
