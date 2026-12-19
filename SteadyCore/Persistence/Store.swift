import Foundation

/// Owns the data files and does all file IO (PLAN §4.2, §4.3, D-23).
///
/// - `steady.json`: the workspace, always written atomically.
/// - `timer.json`: the running timer, separate so it survives quit and crash.
/// - `Backups/`: a copy of `steady.json` at every launch and before an import or restore,
///   rotated by `BackupRotation`.
///
/// Safety rules (K-2): a file that can't be read is moved aside, never overwritten; a file
/// from a newer Steady or with an unknown profile makes the store read-only; nothing replaces
/// `steady.json` without a backup of it first.
public actor Store {
    public static let dataFileName = "steady.json"
    public static let timerFileName = "timer.json"
    public static let backupsFolderName = "Backups"

    public enum LoadResult: Sendable, Equatable {
        case loaded(Workspace)
        /// No data file. Not necessarily a first launch: offer `latestBackup` if there is one.
        case empty(latestBackup: BackupFile?)
        /// The data file was unreadable and has been moved to `movedTo`. Offer `latestBackup`.
        case corrupt(movedTo: URL, latestBackup: BackupFile?)
        /// The data file is fine but this build can't use it; it is left untouched and the
        /// store is read-only until a restore or an import.
        case unsupported(DocumentProblem, latestBackup: BackupFile?)
    }

    public enum StoreError: Error, Sendable, Equatable {
        /// `save` before `load`: the existing file hasn't been checked yet.
        case notLoaded
        /// The data file must not be overwritten (see `LoadResult.unsupported`).
        case readOnly(DocumentProblem)
        /// An import or backup that can't be used.
        case document(DocumentProblem)
    }

    private enum Phase {
        case notLoaded
        case ready
        case readOnly(DocumentProblem)
    }

    public nonisolated let directory: URL
    private let codec: DocumentCodec
    private let clock: any Clock
    private var phase = Phase.notLoaded

    /// - Parameters:
    ///   - directory: where the files live; created when needed.
    ///   - registry: the profiles a document may use.
    ///   - clock: dates backup names and decides backup weeks.
    public init(directory: URL, registry: ProfileRegistry = .shipped, clock: any Clock = SystemClock()) {
        self.directory = directory
        self.codec = DocumentCodec(registry: registry)
        self.clock = clock
    }

    /// `Application Support/Steady` (inside the sandbox container).
    public static func defaultDirectory() throws -> URL {
        try FileManager.default
            .url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appending(path: "Steady", directoryHint: .isDirectory)
    }

    private var dataURL: URL { directory.appending(path: Self.dataFileName) }
    private var timerURL: URL { directory.appending(path: Self.timerFileName) }
    private var backupsURL: URL { directory.appending(path: Self.backupsFolderName, directoryHint: .isDirectory) }
    private var files: FileManager { .default }

    // MARK: Workspace

    /// Reads `steady.json`. Call once per launch: a readable file is backed up first (before
    /// any migration) unless it is identical to the newest backup, then backups are rotated.
    public func load() throws -> LoadResult {
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        guard files.fileExists(atPath: dataURL.path(percentEncoded: false)) else {
            phase = .ready
            return .empty(latestBackup: try latestBackup())
        }
        let data = try Data(contentsOf: dataURL)
        let workspace: Workspace
        do {
            workspace = try codec.decode(data)
        } catch where error.isCorruption {
            let moved = try moveAside(dataURL, base: "steady.corrupt")
            phase = .ready
            return .corrupt(movedTo: moved, latestBackup: try latestBackup())
        } catch {
            phase = .readOnly(error)
            return .unsupported(error, latestBackup: try latestBackup())
        }
        // A launch with unchanged data adds no copy, so the recent slots hold distinct states.
        if try latestBackup().map({ try Data(contentsOf: $0.url) }) != data {
            try makeBackup(of: data, reason: .launch)
        }
        phase = .ready
        return .loaded(workspace)
    }

    /// Writes `workspace` atomically as `steady.json`.
    public func save(_ workspace: Workspace) throws {
        switch phase {
        case .notLoaded: throw StoreError.notLoaded
        case .readOnly(let problem): throw StoreError.readOnly(problem)
        case .ready: break
        }
        try write(workspace)
    }

    // MARK: Backups

    /// All backups, newest first.
    public func backups() throws -> [BackupFile] {
        guard files.fileExists(atPath: backupsURL.path(percentEncoded: false)) else { return [] }
        return try files.contentsOfDirectory(at: backupsURL, includingPropertiesForKeys: nil)
            .compactMap(BackupNaming.parse)
            .sorted(by: BackupFile.newestFirst)
    }

    /// Replaces the data with `backup`, after backing up the current file. Also the way out of
    /// a read-only state.
    public func restore(_ backup: BackupFile) throws -> Workspace {
        let workspace = try decodeOrThrow(Data(contentsOf: backup.url))
        try replaceData(with: workspace, reason: .beforeRestore)
        return workspace
    }

    // MARK: Export and import

    /// Writes the whole workspace to `url` (a `.steady.json` the user picked).
    public func export(_ workspace: Workspace, to url: URL) throws {
        try codec.encode(workspace).write(to: url, options: .atomic)
    }

    /// Replaces the data with the document at `url`. The document is checked completely
    /// before anything changes; the current file is backed up first. The caller confirms
    /// with the user beforehand (§4.3).
    public func importDocument(from url: URL) throws -> Workspace {
        let workspace = try decodeOrThrow(Data(contentsOf: url))
        try replaceData(with: workspace, reason: .beforeImport)
        return workspace
    }

    /// The workspace in the document at `url`, without changing anything: lets the app check a
    /// file before asking the user to replace their data with it.
    public func checkDocument(at url: URL) throws -> Workspace {
        try decodeOrThrow(Data(contentsOf: url))
    }

    // MARK: Erase

    /// Removes everything Steady stored (§4.3 "Erase all data"): the backups, set-aside files,
    /// the timer and last the data file. Files it didn't write are left alone. No backup is
    /// made; the caller confirms with the user beforehand.
    public func eraseAll() throws {
        guard case .notLoaded = phase else {
            if files.fileExists(atPath: backupsURL.path(percentEncoded: false)) {
                try files.removeItem(at: backupsURL)
            }
            let names = files.fileExists(atPath: directory.path(percentEncoded: false))
                ? try files.contentsOfDirectory(atPath: directory.path(percentEncoded: false)) : []
            for name in names where name.hasPrefix("steady.corrupt-") || name.hasPrefix("timer.corrupt-") {
                try files.removeItem(at: directory.appending(path: name))
            }
            try clearTimer()
            if files.fileExists(atPath: dataURL.path(percentEncoded: false)) {
                try files.removeItem(at: dataURL)
            }
            phase = .ready
            return
        }
        throw StoreError.notLoaded
    }

    // MARK: Running timer

    /// The stored running timer, `nil` if there is none. An unreadable `timer.json` is moved
    /// aside and reported as none.
    public func loadTimer() throws -> RunningTimer? {
        guard files.fileExists(atPath: timerURL.path(percentEncoded: false)) else { return nil }
        let data = try Data(contentsOf: timerURL)
        do {
            return try JSONCoding.makeDecoder().decode(RunningTimer.self, from: data)
        } catch {
            _ = try moveAside(timerURL, base: "timer.corrupt")
            return nil
        }
    }

    public func saveTimer(_ timer: RunningTimer) throws {
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONCoding.makeEncoder().encode(timer).write(to: timerURL, options: .atomic)
    }

    public func clearTimer() throws {
        guard files.fileExists(atPath: timerURL.path(percentEncoded: false)) else { return }
        try files.removeItem(at: timerURL)
    }

    // MARK: Private

    private func decodeOrThrow(_ data: Data) throws -> Workspace {
        do {
            return try codec.decode(data)
        } catch {
            throw StoreError.document(error)
        }
    }

    private func write(_ workspace: Workspace) throws {
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        try codec.encode(workspace).write(to: dataURL, options: .atomic)
    }

    /// Backs up the current data file (if any), then writes `workspace` over it.
    private func replaceData(with workspace: Workspace, reason: BackupFile.Reason) throws {
        if files.fileExists(atPath: dataURL.path(percentEncoded: false)) {
            try makeBackup(of: Data(contentsOf: dataURL), reason: reason)
        }
        try write(workspace)
        phase = .ready
    }

    private func makeBackup(of data: Data, reason: BackupFile.Reason) throws {
        try files.createDirectory(at: backupsURL, withIntermediateDirectories: true)
        let now = clock.now
        let url = uniqueURL(in: backupsURL) { BackupNaming.fileName(date: now, reason: reason, sequence: $0) }
        try data.write(to: url, options: .atomic)
        try rotateBackups()
    }

    private func rotateBackups() throws {
        let all = try backups()
        let kept = Set(BackupRotation.kept(all, calendar: clock.calendar).map(\.url))
        for backup in all where !kept.contains(backup.url) {
            try files.removeItem(at: backup.url)
        }
    }

    private func latestBackup() throws -> BackupFile? {
        try backups().first
    }

    /// Moves `url` to `<base>-<UTC stamp>.json` next to it and returns the new location.
    private func moveAside(_ url: URL, base: String) throws -> URL {
        let stamp = clock.now.formatted(BackupNaming.stampStyle)
        let target = uniqueURL(in: directory) { $0 > 1 ? "\(base)-\(stamp)-\($0).json" : "\(base)-\(stamp).json" }
        try files.moveItem(at: url, to: target)
        return target
    }

    /// The first `name(1)`, `name(2)`, … that doesn't exist in `folder`.
    private func uniqueURL(in folder: URL, name: (Int) -> String) -> URL {
        var sequence = 1
        while true {
            let url = folder.appending(path: name(sequence))
            if !files.fileExists(atPath: url.path(percentEncoded: false)) { return url }
            sequence += 1
        }
    }
}
