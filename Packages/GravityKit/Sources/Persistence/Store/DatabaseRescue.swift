import Foundation
import SwiftData

/// Notausgang, wenn sich die Datenbank beim Start nicht öffnen lässt (z. B. nach einer misslungenen Migration).
///
/// Nichts wird gelöscht: Die defekten Dateien wandern in einen Ordner unter Dokumente und bleiben dort
/// in der Dateien-App sichtbar. Danach kann Gravity mit einer leeren Datenbank starten und das neueste
/// Backup einspielen.
public enum DatabaseRescue {
    /// Ort der App-Datenbank, genau wie `GravityModelContainer.make(.persistent(cloudSync: false))` ihn nutzt.
    public static var storeURL: URL {
        ModelConfiguration(schema: Schema(versionedSchema: CurrentSchema.self), cloudKitDatabase: .none).url
    }

    /// Hauptdatei und SQLite-Begleitdateien (`-wal`, `-shm`), soweit vorhanden.
    public static func storeFiles(at url: URL = storeURL) -> [URL] {
        [url, URL(filePath: url.path() + "-wal"), URL(filePath: url.path() + "-shm")]
            .filter { FileManager.default.fileExists(atPath: $0.path()) }
    }

    /// Verschiebt die Datenbank-Dateien nach `folder` und gibt den neuen Ort zurück.
    @discardableResult
    public static func quarantine(storeAt url: URL = storeURL, into folder: URL) throws -> [URL] {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try storeFiles(at: url).map { file in
            let target = folder.appending(path: file.lastPathComponent)
            try FileManager.default.moveItem(at: file, to: target)
            return target
        }
    }

    /// Neuestes JSON-Backup (automatisch oder Sicherheitskopie) im Ordner, nach Änderungsdatum.
    public static func newestBackup(in folder: URL) -> URL? {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.contentModificationDateKey]
        )) ?? []
        return files
            .filter { $0.pathExtension == "json" }
            .max { modified($0) < modified($1) }
    }

    private static func modified(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
    }
}
