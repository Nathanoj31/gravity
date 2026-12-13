import Foundation
@testable import Persistence
import Testing

struct DatabaseRescueTests {
    private let root = FileManager.default.temporaryDirectory.appending(path: "gravity-rescue-\(UUID().uuidString)")

    @Test func quarantineMovesStoreAndCompanionFiles() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let store = root.appending(path: "default.store")
        for suffix in ["", "-wal", "-shm"] {
            try Data("x".utf8).write(to: URL(filePath: store.path() + suffix))
        }
        let folder = root.appending(path: "Defekt")

        let moved = try DatabaseRescue.quarantine(storeAt: store, into: folder)

        #expect(moved.count == 3)
        #expect(DatabaseRescue.storeFiles(at: store).isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path()).count == 3)
    }

    @Test func newestBackupPicksLatestJSON() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let old = root.appending(path: "Gravity-Auto-2026-12-01-0800.json")
        let new = root.appending(path: "Vor-Wiederherstellung-2026-12-02-0900.json")
        try Data("{}".utf8).write(to: old)
        try Data("{}".utf8).write(to: new)
        try Data("x".utf8).write(to: root.appending(path: "notiz.txt"))
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_000)], ofItemAtPath: old.path())
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 2_000)], ofItemAtPath: new.path())

        #expect(DatabaseRescue.newestBackup(in: root)?.lastPathComponent == new.lastPathComponent)
        #expect(DatabaseRescue.newestBackup(in: root.appending(path: "fehlt")) == nil)
    }
}
