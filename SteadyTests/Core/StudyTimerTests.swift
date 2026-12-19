import Foundation
import Testing
@testable import SteadyCore

@Suite("Study timer (M8)")
struct StudyTimerTests {
    private let calendar = Calendar.gregorian("Europe/Berlin")
    private let subject = SubjectID()
    private let other = SubjectID()

    private var t0: Date { calendar.date(2026, 12, 16, 14, 0) }

    private func at(_ minutes: Double) -> Date { t0.addingTimeInterval(minutes * 60) }

    private func started() -> RunningTimer {
        RunningTimer.started(subjectID: subject, at: t0)
    }

    // MARK: Transitions

    @Test("Start runs from now with a heartbeat now")
    func start() {
        let timer = started()
        #expect(timer.isRunning)
        #expect(timer.runningSince == t0 && timer.lastHeartbeat == t0 && timer.intervals.isEmpty)
        #expect(timer.elapsed(at: at(42)) == 42 * 60)
    }

    @Test("Pause closes the interval; resume opens a new one; pauses don't count")
    func pauseResume() throws {
        var timer = started()
        try timer.pause(at: at(20))
        #expect(!timer.isRunning)
        #expect(timer.intervals == [DateInterval(start: t0, end: at(20))])
        #expect(timer.elapsed(at: at(50)) == 20 * 60)
        timer.resume(at: at(50))
        #expect(timer.runningSince == at(50) && timer.lastHeartbeat == at(50))
        #expect(timer.elapsed(at: at(60)) == 30 * 60)
        try timer.pause(at: at(60))
        #expect(timer.intervals.count == 2)
    }

    @Test("Pause and resume are idempotent")
    func idempotent() throws {
        var timer = started()
        timer.resume(at: at(5))
        #expect(timer.runningSince == t0)
        try timer.pause(at: at(10))
        let paused = timer
        try timer.pause(at: at(20))
        #expect(timer == paused)
    }

    @Test("Changing the subject moves the whole session and drops the pin")
    func changeSubject() throws {
        var timer = RunningTimer.started(subjectID: subject, pinnedAssessmentID: AssessmentID(), at: t0)
        try timer.pause(at: at(10))
        timer.resume(at: at(15))
        timer.changeSubject(to: other)
        #expect(timer.subjectID == other && timer.pinnedAssessmentID == nil)
        guard case .saved(let session) = try timer.stop(at: at(25)) else {
            Issue.record("not saved")
            return
        }
        #expect(session.subjectID == other)
        #expect(session.duration == 20 * 60)
        #expect(session.intervals.count == 2 && session.source == .timer)
    }

    @Test("Stopping a running timer saves its intervals up to now")
    func stopRunning() throws {
        var timer = started()
        timer.heartbeat(at: at(25))
        let id = SessionID()
        let result = try timer.stop(at: at(45), sessionID: id)
        #expect(result == .saved(StudySession(
            id: id, subjectID: subject, intervals: [DateInterval(start: t0, end: at(45))], source: .timer)))
    }

    @Test("Stopping a paused timer saves what was studied")
    func stopPaused() throws {
        var timer = started()
        try timer.pause(at: at(30))
        guard case .saved(let session) = try timer.stop(at: at(300)) else {
            Issue.record("not saved")
            return
        }
        #expect(session.duration == 30 * 60)
    }

    // MARK: Minimum length

    @Test("Under a minute is not saved; exactly a minute is")
    func minimum() throws {
        #expect(try started().stop(at: at(59.0 / 60)) == .tooShort(59))
        guard case .saved = try started().stop(at: at(1)) else {
            Issue.record("one minute should be saved")
            return
        }
    }

    // MARK: Heartbeat and gaps

    @Test("Heartbeats move forward while there is no gap")
    func heartbeat() {
        var timer = started()
        let first = timer.heartbeat(at: at(1))
        #expect(first)
        #expect(timer.lastHeartbeat == at(1))
        let second = timer.heartbeat(at: at(31))
        #expect(second)
        #expect(timer.lastHeartbeat == at(31))
        #expect(timer.gapStart(at: at(31)) == nil)
    }

    @Test("Exactly 30 minutes is no gap; a second more is")
    func gapBoundary() {
        let timer = started()
        #expect(timer.gapStart(at: at(30)) == nil)
        #expect(timer.gapStart(at: at(30).addingTimeInterval(1)) == t0)
    }

    @Test("A heartbeat after a gap doesn't cover it, so the question survives a relaunch")
    func heartbeatKeepsGap() throws {
        var timer = started()
        let moved = timer.heartbeat(at: at(45))
        #expect(!moved)
        #expect(timer.lastHeartbeat == t0)
        // As if read back from timer.json after a relaunch.
        let reloaded = try JSONCoding.makeDecoder().decode(
            RunningTimer.self, from: JSONCoding.makeEncoder().encode(timer))
        #expect(reloaded.gapStart(at: at(50)) == t0)
    }

    @Test("A paused timer has no gap, however long")
    func pausedNoGap() throws {
        var timer = started()
        try timer.pause(at: at(10))
        #expect(timer.gapStart(at: at(600)) == nil)
        let moved = timer.heartbeat(at: at(600))
        #expect(moved)
        timer.resume(at: at(600))
        #expect(timer.gapStart(at: at(620)) == nil)
    }

    @Test("Stop, pause: a gap over 30 minutes asks first")
    func gapAsks() {
        var timer = started()
        #expect(throws: TimerQuestion.gap(since: t0)) { try timer.stop(at: at(90)) }
        #expect(throws: TimerQuestion.gap(since: t0)) { try timer.pause(at: at(90)) }
        #expect(timer.isRunning)
    }

    @Test("Keep: the gap counts as studied")
    func keepGap() throws {
        var timer = started()
        timer.keepGap(at: at(90))
        #expect(timer.gapStart(at: at(90)) == nil)
        guard case .saved(let session) = try timer.stop(at: at(90)) else {
            Issue.record("not saved")
            return
        }
        #expect(session.duration == 90 * 60)
    }

    @Test("End at the last heartbeat drops the gap")
    func endAtGap() throws {
        var timer = started()
        timer.heartbeat(at: at(20))
        var since: Date?
        do {
            _ = try timer.stop(at: at(120))
        } catch .gap(let start) {
            since = start
        } catch {}
        #expect(since == at(20))
        guard let since else { return }
        guard case .saved(let session) = try timer.stop(at: at(120), endingAt: since) else {
            Issue.record("not saved")
            return
        }
        #expect(session.intervals == [DateInterval(start: t0, end: at(20))])
    }

    @Test("Ending at a moment inside a pause or before later intervals trims them")
    func endingTrims() throws {
        var timer = started()
        try timer.pause(at: at(10))
        timer.resume(at: at(20))
        try timer.pause(at: at(30))
        timer.resume(at: at(40))
        guard case .saved(let session) = try timer.stop(at: at(50), endingAt: at(25)) else {
            Issue.record("not saved")
            return
        }
        #expect(session.intervals == [DateInterval(start: t0, end: at(10)), DateInterval(start: at(20), end: at(25))])
    }

    // MARK: Long sessions

    @Test("Over six hours asks, suggesting the moment six hours were reached")
    func longAsks() throws {
        var timer = started()
        for minute in stride(from: 1.0, through: 120, by: 1) { timer.heartbeat(at: at(minute)) }
        try timer.pause(at: at(120))
        timer.resume(at: at(180))
        for minute in stride(from: 181.0, through: 430, by: 1) { timer.heartbeat(at: at(minute)) }
        // 120 + 250 = 370 minutes studied.
        #expect(throws: TimerQuestion.longSession(suggestedEnd: at(420))) { try timer.stop(at: at(430)) }
        guard case .saved(let kept) = try timer.stop(at: at(430), keepsLongSession: true) else {
            Issue.record("not saved")
            return
        }
        #expect(kept.duration == 370 * 60)
        guard case .saved(let ended) = try timer.stop(at: at(430), endingAt: at(300), keepsLongSession: true) else {
            Issue.record("not saved")
            return
        }
        #expect(ended.duration == 240 * 60)
    }

    @Test("Exactly six hours doesn't ask")
    func sixHoursExactly() throws {
        var timer = started()
        for minute in stride(from: 1.0, through: 360, by: 1) { timer.heartbeat(at: at(minute)) }
        guard case .saved(let session) = try timer.stop(at: at(360)) else {
            Issue.record("not saved")
            return
        }
        #expect(session.duration == 6 * 3600)
    }

    @Test("An end chosen after the gap answer can still be too long")
    func gapThenLong() throws {
        var timer = started()
        for minute in stride(from: 1.0, through: 400, by: 1) { timer.heartbeat(at: at(minute)) }
        #expect(throws: TimerQuestion.gap(since: at(400))) { try timer.stop(at: at(500)) }
        #expect(throws: TimerQuestion.longSession(suggestedEnd: at(360))) {
            try timer.stop(at: at(500), endingAt: at(400))
        }
    }

    @Test("A clock that went back adds no time")
    func clockBack() throws {
        let timer = started()
        #expect(timer.elapsed(at: at(-5)) == 0)
        #expect(try timer.stop(at: at(-5)) == .tooShort(0))
    }

    @Test("The running timer survives a round trip through timer.json")
    func persistence() async throws {
        try await withTemporaryDirectory { url in
            let store = Store(directory: url)
            var timer = started()
            try timer.pause(at: at(12))
            timer.resume(at: at(15))
            try await store.saveTimer(timer)
            #expect(try await store.loadTimer() == timer)
            try await store.clearTimer()
            #expect(try await store.loadTimer() == nil)
        }
    }
}
