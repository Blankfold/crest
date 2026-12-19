import Foundation
import Testing
@testable import SteadyCore

@Suite("Menu bar label (M8)")
struct MenuBarLabelTests {
    private let calendar = Calendar.gregorian("Europe/Berlin")
    private let profile = TestGrades16Profile()

    /// The label's words in English and German, as the app reads them from the catalog.
    private static let english = try! strings("en")
    private static let german = try! strings("de")

    private static func strings(_ language: String) throws -> MenuBarStrings {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appending(path: "Steady/Resources/Localizable.xcstrings"))
        let catalog = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try #require(catalog["strings"] as? [String: Any])
        func value(_ key: String) throws -> String {
            let entry = try #require(strings[key] as? [String: Any], "\(key) missing")
            let localizations = try #require(entry["localizations"] as? [String: Any])
            let unit = try #require((localizations[language] as? [String: Any])?["stringUnit"] as? [String: Any])
            return try #require(unit["value"] as? String)
        }
        return MenuBarStrings(
            today: try value("menubar.today"), tomorrow: try value("menubar.tomorrow"),
            days: try value("menubar.days"), locale: Locale(identifier: language))
    }

    private func workspace(_ names: [(String, String?)] = [("Alpha", nil)]) -> Workspace {
        var workspace = profile.makeWorkspace(trackingStartedAt: calendar.date(2026, 8, 1))
        workspace.subjects = names.map { Subject(name: $0.0, shortName: $0.1) }
        return workspace
    }

    private func exam(_ subject: Subject, _ date: Date, time: DateComponents? = nil, cancelled: Bool = false) -> Assessment {
        Assessment(
            subjectID: subject.id, kindKey: profile.assessmentKinds[0].key, date: calendar.noon(of: date),
            time: time, isCancelled: cancelled)
    }

    private func clock(_ date: Date) -> FixedClock {
        FixedClock(now: date, timeZone: calendar.timeZone)
    }

    private func texts(_ label: MenuBarLabel) -> [String?] {
        [
            label.text(short: false, strings: Self.english), label.text(short: true, strings: Self.english),
            label.text(short: false, strings: Self.german), label.text(short: true, strings: Self.german),
        ]
    }

    // MARK: Exam countdown

    @Test("0, 1 and n days in both languages and both modes")
    func countdowns() {
        var w = workspace()
        w.assessments = [exam(w.subjects[0], calendar.date(2026, 12, 20))]
        let label = { (now: Date) in MenuBarLabel(workspace: w, timer: nil, clock: clock(now)) }
        #expect(label(calendar.date(2026, 12, 16, 9)) == .exam(name: "Alpha", days: 4))
        #expect(texts(label(calendar.date(2026, 12, 16, 9))) == ["Alpha · 4d", "4d", "Alpha · 4 T", "4 T"])
        #expect(texts(label(calendar.date(2026, 12, 19, 23, 59))) == ["Alpha · tomorrow", "tomorrow", "Alpha · morgen", "morgen"])
        #expect(texts(label(calendar.date(2026, 12, 20, 0, 0))) == ["Alpha · today", "today", "Alpha · heute", "heute"])
        #expect(texts(label(calendar.date(2026, 12, 18, 9))) == ["Alpha · 2d", "2d", "Alpha · 2 T", "2 T"])
    }

    @Test("Days are calendar days, across midnight and daylight saving")
    func calendarDays() {
        var w = workspace()
        w.assessments = [exam(w.subjects[0], calendar.date(2027, 3, 29))]
        // 23:59 on 27 March → 2 days; 00:01 on 28 March (a 23-hour day) → 1 day.
        #expect(MenuBarLabel(workspace: w, timer: nil, clock: clock(calendar.date(2027, 3, 27, 23, 59)))
            == .exam(name: "Alpha", days: 2))
        #expect(MenuBarLabel(workspace: w, timer: nil, clock: clock(calendar.date(2027, 3, 28, 0, 1)))
            == .exam(name: "Alpha", days: 1))
    }

    @Test("An exam with a time drops off after that time, one without at the end of its day")
    func dropOff() {
        var w = workspace([("Alpha", nil), ("Betamaxology", "Beta")])
        w.assessments = [
            exam(w.subjects[0], calendar.date(2026, 12, 16), time: DateComponents(hour: 10, minute: 0)),
            exam(w.subjects[1], calendar.date(2026, 12, 16)),
        ]
        #expect(MenuBarLabel(workspace: w, timer: nil, clock: clock(calendar.date(2026, 12, 16, 10, 0)))
            == .exam(name: "Alpha", days: 0))
        #expect(MenuBarLabel(workspace: w, timer: nil, clock: clock(calendar.date(2026, 12, 16, 10, 0)).advanced(1))
            == .exam(name: "Beta", days: 0))
        #expect(MenuBarLabel(workspace: w, timer: nil, clock: clock(calendar.date(2026, 12, 16, 23, 59)))
            == .exam(name: "Beta", days: 0))
        #expect(MenuBarLabel(workspace: w, timer: nil, clock: clock(calendar.date(2026, 12, 17, 0, 0))) == .icon)
    }

    @Test("Cancelled exams don't show; no exam and no timer: the icon alone")
    func iconOnly() {
        var w = workspace()
        #expect(MenuBarLabel(workspace: w, timer: nil, clock: clock(calendar.date(2026, 12, 16))) == .icon)
        #expect(MenuBarLabel(workspace: nil, timer: nil, clock: clock(calendar.date(2026, 12, 16))) == .icon)
        w.assessments = [exam(w.subjects[0], calendar.date(2026, 12, 20), cancelled: true)]
        #expect(MenuBarLabel(workspace: w, timer: nil, clock: clock(calendar.date(2026, 12, 16))) == .icon)
        #expect(texts(.icon) == [nil, nil, nil, nil])
    }

    @Test("The short name is used when set; long names are cut to 12 characters")
    func names() {
        #expect(MenuBarLabel.name(of: Subject(name: "Betamaxology", shortName: "Beta")) == "Beta")
        #expect(MenuBarLabel.name(of: Subject(name: "Alpha", shortName: "  ")) == "Alpha")
        #expect(MenuBarLabel.name(of: Subject(name: "Communications")) == "Communicati…")
        #expect(MenuBarLabel.name(of: Subject(name: "Communications")).count == 12)
        #expect(MenuBarLabel.name(of: Subject(name: "Abcdefghijkl")) == "Abcdefghijkl")
        #expect(MenuBarLabel.name(of: Subject(name: "Fine Arts Class")) == "Fine Arts C…")
        #expect(MenuBarLabel.name(of: Subject(name: "Theory and Practice")) == "Theory and…")
        #expect(MenuBarLabel.name(of: Subject(name: "Reading club 2")) == "Reading clu…")
        #expect(MenuBarLabel.name(of: Subject(name: "Seminar  Unit X")) == "Seminar  Un…")
        #expect(MenuBarLabel.name(of: Subject(name: "Elective    Info")) == "Elective…")
    }

    // MARK: Timer

    @Test("Timer label: running, paused, short mode, both languages")
    func timer() throws {
        var w = workspace()
        w.assessments = [exam(w.subjects[0], calendar.date(2026, 12, 20))]
        let start = calendar.date(2026, 12, 16, 14)
        var timer = RunningTimer.started(subjectID: w.subjects[0].id, at: start)
        let running = MenuBarLabel(workspace: w, timer: timer, clock: clock(start.addingTimeInterval(42 * 60 + 59)))
        #expect(running == .timer(name: "Alpha", minutes: 42, isPaused: false))
        #expect(texts(running) == ["● 0:42 Alpha", "● 0:42", "● 0:42 Alpha", "● 0:42"])
        timer.heartbeat(at: start.addingTimeInterval(25 * 60))
        try timer.pause(at: start.addingTimeInterval(42 * 60))
        let paused = MenuBarLabel(workspace: w, timer: timer, clock: clock(start.addingTimeInterval(3 * 3600)))
        #expect(texts(paused) == ["❚❚ 0:42 Alpha", "❚❚ 0:42", "❚❚ 0:42 Alpha", "❚❚ 0:42"])
    }

    @Test("h:mm over an hour and across midnight")
    func hoursMinutes() {
        #expect(MenuBarLabel.hoursMinutes(0) == "0:00")
        #expect(MenuBarLabel.hoursMinutes(65) == "1:05")
        #expect(MenuBarLabel.hoursMinutes(12 * 60 + 30) == "12:30")
        var w = workspace()
        w.subjects[0].shortName = "Alp"
        let timer = RunningTimer.started(subjectID: w.subjects[0].id, at: calendar.date(2026, 12, 16, 23, 30))
        let label = MenuBarLabel(workspace: w, timer: timer, clock: clock(calendar.date(2026, 12, 17, 1, 5)))
        #expect(label.text(short: false, strings: Self.english) == "● 1:35 Alp")
    }

    // MARK: Next change

    @Test("While running it changes at the next whole minute; paused never")
    func nextChangeTimer() throws {
        let w = workspace()
        let start = calendar.date(2026, 12, 16, 14)
        var timer = RunningTimer.started(subjectID: w.subjects[0].id, at: start)
        let now = start.addingTimeInterval(42 * 60 + 20)
        #expect(MenuBarLabel.nextChange(workspace: w, timer: timer, clock: clock(now)) == start.addingTimeInterval(43 * 60))
        timer.heartbeat(at: now.addingTimeInterval(-20 * 60))
        try timer.pause(at: now)
        #expect(MenuBarLabel.nextChange(workspace: w, timer: timer, clock: clock(now)) == nil)
    }

    @Test("With an exam it changes at midnight or when the exam drops off, whichever is first")
    func nextChangeExam() {
        var w = workspace()
        #expect(MenuBarLabel.nextChange(workspace: w, timer: nil, clock: clock(calendar.date(2026, 12, 16))) == nil)
        w.assessments = [exam(w.subjects[0], calendar.date(2026, 12, 20))]
        #expect(MenuBarLabel.nextChange(workspace: w, timer: nil, clock: clock(calendar.date(2026, 12, 16, 9)))
            == calendar.date(2026, 12, 17))
        w.assessments = [exam(w.subjects[0], calendar.date(2026, 12, 16), time: DateComponents(hour: 10, minute: 30))]
        #expect(MenuBarLabel.nextChange(workspace: w, timer: nil, clock: clock(calendar.date(2026, 12, 16, 9)))
            == calendar.date(2026, 12, 16, 10, 30).addingTimeInterval(1))
    }
}

private extension FixedClock {
    func advanced(_ seconds: TimeInterval) -> FixedClock {
        var clock = self
        clock.now = now.addingTimeInterval(seconds)
        return clock
    }
}
