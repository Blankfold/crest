import Foundation

/// One backup file in `Backups/` (PLAN D-23).
public struct BackupFile: Sendable, Hashable {
    public enum Reason: String, Sendable, Hashable, CaseIterable {
        /// The data file as it was when Steady started.
        case launch
        /// The data file just before an import replaced it.
        case beforeImport = "before-import"
        /// The data file just before a backup was restored over it.
        case beforeRestore = "before-restore"
    }

    public let url: URL
    /// When it was made (whole seconds, from the file name).
    public let date: Date
    public let reason: Reason
    /// Tells apart backups made in the same second (1, 2, …).
    let sequence: Int

    /// Newest first: by date, then by sequence.
    static func newestFirst(_ a: BackupFile, _ b: BackupFile) -> Bool {
        a.date != b.date ? a.date > b.date : a.sequence > b.sequence
    }
}

/// File names: `steady-20261216T001057Z-launch.json`, `…-launch-2.json` for a second one
/// in the same second. The date is UTC and part of the name, so ordering never depends on
/// file system metadata.
enum BackupNaming {
    static let prefix = "steady-"
    static let suffix = ".json"

    static let stampStyle = Date.ISO8601FormatStyle(
        dateSeparator: .omitted, dateTimeSeparator: .standard, timeSeparator: .omitted,
        timeZone: TimeZone(secondsFromGMT: 0)!)

    static func fileName(date: Date, reason: BackupFile.Reason, sequence: Int) -> String {
        let counter = sequence > 1 ? "-\(sequence)" : ""
        return "\(prefix)\(date.formatted(stampStyle))-\(reason.rawValue)\(counter)\(suffix)"
    }

    static func parse(_ url: URL) -> BackupFile? {
        let name = url.lastPathComponent
        guard name.hasPrefix(prefix), name.hasSuffix(suffix) else { return nil }
        let body = name.dropFirst(prefix.count).dropLast(suffix.count)
        // "20261216T001057Z-launch-2"
        guard let dash = body.firstIndex(of: "-"),
            let date = try? Date(String(body[..<dash]), strategy: stampStyle)
        else { return nil }
        var parts = body[body.index(after: dash)...].split(separator: "-").map(String.init)
        var sequence = 1
        if let last = parts.last, let number = Int(last), number > 1 {
            sequence = number
            parts.removeLast()
        }
        guard let reason = BackupFile.Reason(rawValue: parts.joined(separator: "-")) else { return nil }
        return BackupFile(url: url, date: date, reason: reason, sequence: sequence)
    }
}

/// Which backups to keep (PLAN D-23): the 10 newest, then from the older ones the newest of
/// each calendar week, newest weeks first, up to 20 files in all. Everything else is deleted.
public enum BackupRotation {
    public static let recentCount = 10
    public static let maximumCount = 20

    /// The backups to keep, newest first. Weeks follow `calendar` (time zone, first weekday).
    public static func kept(_ backups: [BackupFile], calendar: Calendar) -> [BackupFile] {
        let sorted = backups.sorted(by: BackupFile.newestFirst)
        var kept = Array(sorted.prefix(recentCount))
        var weeks = Set<Date>()
        for backup in sorted.dropFirst(recentCount) where kept.count < maximumCount {
            let week = calendar.dateInterval(of: .weekOfYear, for: backup.date)?.start ?? backup.date
            if weeks.insert(week).inserted {
                kept.append(backup)
            }
        }
        return kept
    }
}
