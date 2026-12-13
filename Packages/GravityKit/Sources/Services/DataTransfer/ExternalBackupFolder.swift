import Foundation

/// Ordner außerhalb der App (z. B. in iCloud Drive), in den automatische Backups zusätzlich kopiert werden.
///
/// Die App-eigenen Backups liegen im Dokumente-Ordner der App und verschwinden, wenn die App gelöscht wird.
/// Einen über „Dateien“ gewählten Ordner merkt sich Gravity als Lesezeichen (Security-Scoped Bookmark).
/// Das braucht keine iCloud-Capability und funktioniert darum auch mit dem kostenlosen Personal Team.
struct ExternalBackupFolder {
    private let defaults: UserDefaults

    private enum Keys {
        static let bookmark = "backup.external.bookmark"
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    var isConfigured: Bool {
        defaults.data(forKey: Keys.bookmark) != nil
    }

    /// Merkt sich den Ordner. Die URL muss aus einem Ordner-Auswahldialog stammen.
    func remember(_ url: URL) throws {
        let data = try Self.accessing(url) {
            try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
        }
        defaults.set(data, forKey: Keys.bookmark)
    }

    func forget() {
        defaults.removeObject(forKey: Keys.bookmark)
    }

    /// Gewählter Ordner; erneuert ein veraltetes Lesezeichen still.
    func resolve() throws -> URL? {
        guard let data = defaults.data(forKey: Keys.bookmark) else { return nil }
        var isStale = false
        let url = try URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &isStale)
        if isStale {
            try? remember(url)
        }
        return url
    }

    /// Schreibt eine Datei in den Ordner und behält dort höchstens `keep` Dateien mit `prefix`.
    func write(_ data: Data, named name: String, pruning prefix: String, keep: Int) throws {
        guard let folder = try resolve() else { return }
        try Self.accessing(folder) {
            let target = folder.appending(path: name)
            try Self.coordinatedWrite(data, to: target)
            let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
                .filter { $0.lastPathComponent.hasPrefix(prefix) }
                .sorted { $0.lastPathComponent > $1.lastPathComponent }
            for file in files.dropFirst(keep) {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }

    private static func accessing<T>(_ url: URL, _ work: () throws -> T) throws -> T {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer {
            if isScoped { url.stopAccessingSecurityScopedResource() }
        }
        return try work()
    }

    /// iCloud-Drive-Ordner gehören einem File Provider: über `NSFileCoordinator` schreiben.
    private static func coordinatedWrite(_ data: Data, to url: URL) throws {
        var coordinationError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &coordinationError) { target in
            do {
                try data.write(to: target, options: .atomic)
            } catch {
                writeError = error
            }
        }
        if let error = coordinationError ?? writeError {
            throw error
        }
    }
}
