import Foundation
import Testing
@testable import SteadyCore

@Suite struct BackupTests {
    let calendar = Calendar.gregorian("Europe/Berlin")
    let folder = URL(filePath: "/tmp/Backups", directoryHint: .isDirectory)

    func backup(_ date: Date, _ reason: BackupFile.Reason = .launch, sequence: Int = 1) -> BackupFile {
        let name = BackupNaming.fileName(date: date, reason: reason, sequence: sequence)
        return BackupNaming.parse(folder.appending(path: name))!
    }

    @Test func namesAreReadableAndParseBack() {
        let date = Date(timeIntervalSince1970: 1_800_000_000)   // 2027-01-15 08:00:00 UTC
        #expect(BackupNaming.fileName(date: date, reason: .launch, sequence: 1)
                == "steady-20270115T080000Z-launch.json")
        #expect(BackupNaming.fileName(date: date, reason: .beforeImport, sequence: 3)
                == "steady-20270115T080000Z-before-import-3.json")
        for reason in BackupFile.Reason.allCases {
            for sequence in [1, 2, 12] {
                let parsed = backup(date, reason, sequence: sequence)
                #expect(parsed.date == date && parsed.reason == reason && parsed.sequence == sequence)
            }
        }
    }

    @Test func foreignFilesAreNotBackups() {
        for name in ["notes.txt", "steady.json", "steady-garbage-launch.json",
                     "steady-20270115T080000Z-unknown.json", "steady-20270115T080000Z-launch.txt"] {
            #expect(BackupNaming.parse(folder.appending(path: name)) == nil, "\(name)")
        }
    }

    @Test func sameSecondBackupsOrderBySequence() {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let sorted = [backup(date, sequence: 1), backup(date, sequence: 3), backup(date, sequence: 2)]
            .sorted(by: BackupFile.newestFirst)
        #expect(sorted.map(\.sequence) == [3, 2, 1])
    }

    @Test func fewBackupsAreAllKept() {
        let start = calendar.date(2027, 3, 1, 12)
        let backups = (0..<15).map { backup(start.addingTimeInterval(Double($0) * 7 * 86_400)) }
        #expect(BackupRotation.kept(backups, calendar: calendar).count == 15)
    }

    @Test func rotationKeepsTenNewestThenOnePerOlderWeek() {
        // Three launches a day for 120 days: more than 10 older weeks.
        let start = calendar.date(2027, 3, 1, 8)
        var backups: [BackupFile] = []
        for day in 0..<120 {
            for hour in [0, 4, 10] {
                let date = calendar.date(byAdding: .day, value: day, to: start)!.addingTimeInterval(Double(hour) * 3600)
                backups.append(backup(date))
            }
        }
        let kept = BackupRotation.kept(backups.shuffled(), calendar: calendar)
        #expect(kept.count == BackupRotation.maximumCount)

        let newest = backups.sorted(by: BackupFile.newestFirst)
        #expect(Array(kept.prefix(10)) == Array(newest.prefix(10)))

        // The other 10: the newest backup of each older week, newest weeks first, one per week.
        let weekly = kept.dropFirst(10)
        let weeks = weekly.map { calendar.dateInterval(of: .weekOfYear, for: $0.date)!.start }
        #expect(Set(weeks).count == 10)
        #expect(weeks == weeks.sorted(by: >))
        for backup in weekly {
            let week = calendar.dateInterval(of: .weekOfYear, for: backup.date)!
            let olderInWeek = newest.dropFirst(10).filter { week.contains($0.date) }
            #expect(olderInWeek.first == backup)
        }
    }

    @Test func weeklyBackupsReachBackWhenLaunchesAreRare() {
        // One launch every 10 days for a year: 37 backups, 20 kept, the 10 oldest kept are weekly.
        let start = calendar.date(2027, 1, 1, 9)
        let backups = (0..<37).map { backup(start.addingTimeInterval(Double($0) * 10 * 86_400)) }
        let kept = BackupRotation.kept(backups, calendar: calendar)
        let newest = backups.sorted(by: BackupFile.newestFirst)
        #expect(kept == Array(newest.prefix(20)))
    }
}
