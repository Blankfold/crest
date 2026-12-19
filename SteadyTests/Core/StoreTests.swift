import Foundation
import Testing
@testable import SteadyCore

@Suite struct StoreTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    let profile = TestGrades16Profile()

    func store(_ dir: URL, at date: Date? = nil) -> Store {
        Store(directory: dir, registry: .testOnly, clock: FixedClock(now: date ?? t0, timeZone: .gmt))
    }

    func sampleWorkspace() -> Workspace {
        var workspace = profile.makeWorkspace(trackingStartedAt: t0)
        workspace.subjects = [Subject(name: "Maths", catalogKey: "maths")]
        return workspace
    }

    func dataFile(_ dir: URL) -> URL { dir.appending(path: Store.dataFileName) }
    func contents(_ dir: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: dir.path(percentEncoded: false)).sorted()
    }

    // MARK: Erase and check (M11)

    @Test func eraseAllRemovesEverythingSteadyWroteAndNothingElse() async throws {
        try await withTemporaryDirectory { dir in
            let first = store(dir)
            _ = try await first.load()
            try await first.save(sampleWorkspace())
            let second = store(dir, at: t0.addingTimeInterval(60))
            _ = try await second.load()   // makes a backup
            try Data("x".utf8).write(to: dir.appending(path: "steady.corrupt-20260101T000000Z.json"))
            try Data("x".utf8).write(to: dir.appending(path: "timer.json"))
            try Data("x".utf8).write(to: dir.appending(path: "notes.txt"))

            try await second.eraseAll()
            #expect(try contents(dir) == ["notes.txt"])
            #expect(try await second.backups().isEmpty)
            // Ready for a new setup.
            try await second.save(sampleWorkspace())
            #expect(try contents(dir) == ["notes.txt", Store.dataFileName])
        }
    }

    @Test func eraseBeforeLoadIsRefused() async throws {
        try await withTemporaryDirectory { dir in
            await #expect(throws: Store.StoreError.notLoaded) { try await store(dir).eraseAll() }
        }
    }

    @Test func checkingADocumentChangesNothing() async throws {
        try await withTemporaryDirectory { dir in
            let s = store(dir)
            _ = try await s.load()
            let good = dir.appending(path: "good.json")
            try await s.export(sampleWorkspace(), to: good)
            let bad = dir.appending(path: "bad.json")
            try Data("not json".utf8).write(to: bad)

            #expect(try await s.checkDocument(at: good) == sampleWorkspaceDecoded(Data(contentsOf: good)))
            await #expect(throws: Store.StoreError.document(.unreadable)) { try await s.checkDocument(at: bad) }
            #expect(try contents(dir) == ["bad.json", "good.json"])
        }
    }

    // MARK: Round trip

    @Test func saveAndReloadInATemporaryDirectory() async throws {
        try await withTemporaryDirectory { dir in
            let workspace = sampleWorkspace()
            let first = store(dir)
            #expect(try await first.load() == .empty(latestBackup: nil))
            try await first.save(workspace)
            #expect(try contents(dir) == [Store.dataFileName])

            let second = store(dir, at: t0.addingTimeInterval(60))
            #expect(try await second.load() == .loaded(workspace))
            // The launch made a backup of exactly the bytes on disk.
            let backups = try await second.backups()
            #expect(backups.count == 1 && backups[0].reason == .launch)
            #expect(try Data(contentsOf: backups[0].url) == Data(contentsOf: dataFile(dir)))
        }
    }

    @Test func saveBeforeLoadIsRefused() async throws {
        try await withTemporaryDirectory { dir in
            await #expect(throws: Store.StoreError.notLoaded) { try await store(dir).save(sampleWorkspace()) }
            let names = try contents(dir)
            #expect(names.isEmpty)
        }
    }

    @Test func launchBackupKeepsTheOriginalBytesBeforeAnyRewrite() async throws {
        try await withTemporaryDirectory { dir in
            // A valid document in a different (compact) layout than Steady writes.
            let compact = try JSONCoding.makeCompactEncoder().encode(sampleWorkspace())
            try compact.write(to: dataFile(dir))
            let s = store(dir)
            #expect(try await s.load() == .loaded(sampleWorkspaceDecoded(compact)))
            let backup = try #require(try await s.backups().first)
            #expect(try Data(contentsOf: backup.url) == compact)
        }
    }

    func sampleWorkspaceDecoded(_ data: Data) throws -> Workspace {
        try DocumentCodec(registry: .testOnly).decode(data)
    }

    @Test func emptyDirectoryWithBackupsOffersTheLatest() async throws {
        try await withTemporaryDirectory { dir in
            let s = store(dir)
            _ = try await s.load()
            try await s.save(sampleWorkspace())
            _ = try await store(dir, at: t0.addingTimeInterval(60)).load()   // makes a backup
            try FileManager.default.removeItem(at: dataFile(dir))

            guard case .empty(let latest?) = try await store(dir, at: t0.addingTimeInterval(120)).load() else {
                Issue.record("expected .empty with a backup"); return
            }
            #expect(latest.date == t0.addingTimeInterval(60))
        }
    }

    // MARK: Corrupt and unsupported files

    @Test func corruptFileIsMovedAsideNotOverwritten() async throws {
        try await withTemporaryDirectory { dir in
            let s1 = store(dir)
            _ = try await s1.load()
            try await s1.save(sampleWorkspace())
            _ = try await store(dir, at: t0.addingTimeInterval(60)).load()   // a launch backup

            let garbage = Data("{\"schemaVersion\": 1, \"subjects\": [".utf8)
            try garbage.write(to: dataFile(dir))
            let s2 = store(dir, at: t0.addingTimeInterval(120))
            guard case .corrupt(let moved, let latest?) = try await s2.load() else {
                Issue.record("expected .corrupt with a backup"); return
            }
            #expect(moved.lastPathComponent == "steady.corrupt-20270115T080200Z.json")
            #expect(try Data(contentsOf: moved) == garbage)
            #expect(!FileManager.default.fileExists(atPath: dataFile(dir).path(percentEncoded: false)))
            #expect(latest.reason == .launch)
            #expect(try await s2.backups().count == 1)   // the corrupt file was not backed up over it

            // Starting over writes a new file and leaves the quarantined one alone.
            try await s2.save(sampleWorkspace())
            #expect(try Data(contentsOf: moved) == garbage)
            // A second corrupt file in the same second gets its own name.
            try garbage.write(to: dataFile(dir))
            guard case .corrupt(let moved2, _) = try await store(dir, at: t0.addingTimeInterval(120)).load() else {
                Issue.record("expected .corrupt"); return
            }
            #expect(moved2.lastPathComponent == "steady.corrupt-20270115T080200Z-2.json")
        }
    }

    @Test func newerSchemaMakesTheStoreReadOnly() async throws {
        try await withTemporaryDirectory { dir in
            let future = Data(#"{"schemaVersion":99,"somethingNew":true}"#.utf8)
            try future.write(to: dataFile(dir))
            let s = store(dir)
            #expect(try await s.load() == .unsupported(.schemaTooNew(found: 99, supported: 1), latestBackup: nil))
            await #expect(throws: Store.StoreError.readOnly(.schemaTooNew(found: 99, supported: 1))) {
                try await s.save(sampleWorkspace())
            }
            #expect(try Data(contentsOf: dataFile(dir)) == future)
            #expect(try contents(dir) == [Store.dataFileName])
        }
    }

    @Test func unknownProfileMakesTheStoreReadOnly() async throws {
        try await withTemporaryDirectory { dir in
            var other = sampleWorkspace()
            other.profile.profileID = "not.installed"
            let bytes = try DocumentCodec(registry: .testOnly).encode(other)
            try bytes.write(to: dataFile(dir))
            let s = store(dir)
            let problem = DocumentProblem.unknownProfile(profileID: "not.installed", rulesetVersion: "v1")
            #expect(try await s.load() == .unsupported(problem, latestBackup: nil))
            await #expect(throws: Store.StoreError.readOnly(problem)) { try await s.save(sampleWorkspace()) }
            #expect(try Data(contentsOf: dataFile(dir)) == bytes)
        }
    }

    @Test func restoringABackupLeavesReadOnlyAndKeepsTheReplacedFile() async throws {
        try await withTemporaryDirectory { dir in
            let workspace = sampleWorkspace()
            let s1 = store(dir)
            _ = try await s1.load()
            try await s1.save(workspace)
            _ = try await store(dir, at: t0.addingTimeInterval(60)).load()

            let future = Data(#"{"schemaVersion":99}"#.utf8)
            try future.write(to: dataFile(dir))
            let s2 = store(dir, at: t0.addingTimeInterval(120))
            guard case .unsupported(_, let latest?) = try await s2.load() else {
                Issue.record("expected .unsupported with a backup"); return
            }
            #expect(try await s2.restore(latest) == workspace)
            try await s2.save(workspace)   // writable again
            let saved = try await s2.backups().first { $0.reason == .beforeRestore }
            #expect(try Data(contentsOf: try #require(saved).url) == future)
        }
    }

    // MARK: Export and import

    @Test func exportThenImportReplacesDataAfterABackup() async throws {
        try await withTemporaryDirectory { dir in
            let original = sampleWorkspace()
            var other = profile.makeWorkspace(trackingStartedAt: t0.addingTimeInterval(999))
            other.subjects = [Subject(name: "History", catalogKey: "history")]

            let s = store(dir)
            _ = try await s.load()
            try await s.save(original)
            let originalBytes = try Data(contentsOf: dataFile(dir))

            let exportURL = dir.appending(path: "Other.steady.json")
            try await s.export(other, to: exportURL)
            #expect(try await s.importDocument(from: exportURL) == other)

            #expect(try await store(dir, at: t0.addingTimeInterval(60)).load() == .loaded(other))
            let before = try await s.backups().first { $0.reason == .beforeImport }
            #expect(try Data(contentsOf: try #require(before).url) == originalBytes)
        }
    }

    @Test func importOfAnUnusableFileChangesNothing() async throws {
        try await withTemporaryDirectory { dir in
            let s = store(dir)
            _ = try await s.load()
            try await s.save(sampleWorkspace())
            let bytes = try Data(contentsOf: dataFile(dir))

            let bad = dir.appending(path: "bad.steady.json")
            try Data("hello".utf8).write(to: bad)
            await #expect(throws: Store.StoreError.document(.unreadable)) { try await s.importDocument(from: bad) }
            try Data(#"{"schemaVersion":7}"#.utf8).write(to: bad)
            await #expect(throws: Store.StoreError.document(.schemaTooNew(found: 7, supported: 1))) {
                try await s.importDocument(from: bad)
            }
            #expect(try Data(contentsOf: dataFile(dir)) == bytes)
            #expect(try await s.backups().isEmpty)
        }
    }

    // MARK: Backup rotation on disk

    @Test func launchesRotateBackupsOnDisk() async throws {
        try await withTemporaryDirectory { dir in
            let s = store(dir)
            _ = try await s.load()
            try await s.save(sampleWorkspace())
            // 60 launches with changed data, one every 2 days: more than 10 older weeks.
            var last: Store = s
            for n in 1...60 {
                last = store(dir, at: t0.addingTimeInterval(Double(n) * 2 * 86_400))
                _ = try await last.load()
                var changed = sampleWorkspace()
                changed.subjects[0].name = "Maths \(n)"
                try await last.save(changed)
            }
            let onDisk = try await last.backups()
            #expect(onDisk.count == BackupRotation.maximumCount)
            #expect(onDisk.first?.date == t0.addingTimeInterval(120 * 86_400))
            let names = try FileManager.default.contentsOfDirectory(
                atPath: dir.appending(path: Store.backupsFolderName).path(percentEncoded: false))
            #expect(names.count == BackupRotation.maximumCount)
        }
    }

    @Test func launchWithUnchangedDataAddsNoBackup() async throws {
        try await withTemporaryDirectory { dir in
            let s = store(dir)
            _ = try await s.load()
            try await s.save(sampleWorkspace())
            _ = try await store(dir, at: t0.addingTimeInterval(60)).load()
            _ = try await store(dir, at: t0.addingTimeInterval(120)).load()   // same bytes
            #expect(try await s.backups().count == 1)

            var changed = sampleWorkspace()
            changed.subjects = []
            let s2 = store(dir, at: t0.addingTimeInterval(180))
            _ = try await s2.load()
            try await s2.save(changed)
            _ = try await store(dir, at: t0.addingTimeInterval(240)).load()   // new bytes
            let backups = try await s.backups()
            #expect(backups.count == 2)
            #expect(try Data(contentsOf: backups[0].url) == Data(contentsOf: dataFile(dir)))
        }
    }

    // MARK: Running timer

    @Test func timerFileRoundTripsAndClears() async throws {
        try await withTemporaryDirectory { dir in
            let s = store(dir)
            #expect(try await s.loadTimer() == nil)
            let timer = RunningTimer(subjectID: SubjectID(), runningSince: t0, lastHeartbeat: t0)
            try await s.saveTimer(timer)
            #expect(try await s.loadTimer() == timer)
            try await s.clearTimer()
            #expect(try await s.loadTimer() == nil)
            try await s.clearTimer()   // no file: fine
        }
    }

    @Test func corruptTimerFileIsMovedAside() async throws {
        try await withTemporaryDirectory { dir in
            try Data("{".utf8).write(to: dir.appending(path: Store.timerFileName))
            #expect(try await store(dir).loadTimer() == nil)
            #expect(try contents(dir) == ["timer.corrupt-20270115T080000Z.json"])
        }
    }
}
