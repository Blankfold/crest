import Foundation

// The study timer's state machine (PLAN §5.2, §7.2, D-06, K-3). Pure: every transition takes
// the moment it happens, so it is tested with a fake clock. The app stores the result in
// `timer.json` after each change.

/// The timer's thresholds (PLAN §7.2). Product rules, not grading rules.
public enum TimerRules {
    /// A running timer without a heartbeat for longer than this asks whether you were
    /// studying (sleep, quit or crash).
    public static let gapThreshold: TimeInterval = 30 * 60
    /// A session longer than this asks before it is saved.
    public static let longSessionThreshold: TimeInterval = 6 * 60 * 60
    /// Sessions shorter than this are not saved.
    public static let minimumSession: TimeInterval = 60
    /// How often a running timer writes its heartbeat.
    public static let heartbeatInterval: TimeInterval = 60
}

/// A question the timer needs answered before it can go on (PLAN §7.2).
public enum TimerQuestion: Error, Sendable, Hashable {
    /// The timer ran without a heartbeat since `since` (the Mac slept, or Steady was quit or
    /// crashed). Answers: keep the time (`keepGap`), or end the session at `since`.
    case gap(since: Date)
    /// The session is longer than `TimerRules.longSessionThreshold`. Answers: keep it, or
    /// end it at a time the user picks; `suggestedEnd` is when it reached the threshold.
    case longSession(suggestedEnd: Date)
}

/// What stopping the timer produced.
public enum TimerStopResult: Sendable, Hashable {
    case saved(StudySession)
    /// Shorter than `TimerRules.minimumSession`: nothing is saved.
    case tooShort(TimeInterval)
}

extension RunningTimer {
    /// A timer that starts running at `now`.
    public static func started(
        subjectID: SubjectID, pinnedAssessmentID: AssessmentID? = nil, at now: Date
    ) -> RunningTimer {
        RunningTimer(
            subjectID: subjectID, pinnedAssessmentID: pinnedAssessmentID, runningSince: now,
            lastHeartbeat: now)
    }

    public var isRunning: Bool { runningSince != nil }

    /// The intervals studied so far, the running one up to `now`. A clock that went back
    /// before `runningSince` adds nothing.
    public func intervals(at now: Date) -> [DateInterval] {
        guard let runningSince, now > runningSince else { return intervals }
        return intervals + [DateInterval(start: runningSince, end: now)]
    }

    /// Studied time so far (pauses excluded).
    public func elapsed(at now: Date) -> TimeInterval {
        intervals(at: now).reduce(0) { $0 + $1.duration }
    }

    /// The last heartbeat, if the timer is running and has had none for longer than
    /// `TimerRules.gapThreshold`.
    public func gapStart(at now: Date) -> Date? {
        guard isRunning, now.timeIntervalSince(lastHeartbeat) > TimerRules.gapThreshold else { return nil }
        return lastHeartbeat
    }

    /// The time so far as a session (for showing study time while the timer runs).
    public func provisionalSession(at now: Date) -> StudySession {
        StudySession(
            subjectID: subjectID, pinnedAssessmentID: pinnedAssessmentID, intervals: intervals(at: now),
            source: .timer)
    }

    // MARK: Transitions

    /// Records that the app is alive at `now`. Returns `false` and changes nothing if there
    /// is an unanswered gap: the heartbeat must not cover it, so the question survives a
    /// relaunch. Nothing to do while paused.
    @discardableResult
    public mutating func heartbeat(at now: Date) -> Bool {
        guard isRunning else { return true }
        guard gapStart(at: now) == nil else { return false }
        lastHeartbeat = max(lastHeartbeat, now)
        return true
    }

    /// "Keep": the time since the last heartbeat counts as studied.
    public mutating func keepGap(at now: Date) {
        guard isRunning else { return }
        lastHeartbeat = max(lastHeartbeat, now)
    }

    /// Pauses a running timer. Throws `.gap` while a gap is unanswered (pausing would keep it).
    public mutating func pause(at now: Date) throws(TimerQuestion) {
        guard let runningSince else { return }
        if let since = gapStart(at: now) { throw .gap(since: since) }
        if now > runningSince { intervals.append(DateInterval(start: runningSince, end: now)) }
        self.runningSince = nil
        lastHeartbeat = max(lastHeartbeat, now)
    }

    /// Resumes a paused timer.
    public mutating func resume(at now: Date) {
        guard runningSince == nil else { return }
        runningSince = now
        lastHeartbeat = now
    }

    /// Moves the whole session to another subject (§5.7). A pin to an exam goes with the old
    /// subject.
    public mutating func changeSubject(to subjectID: SubjectID) {
        guard subjectID != self.subjectID else { return }
        self.subjectID = subjectID
        pinnedAssessmentID = nil
    }

    /// Ends the session.
    ///
    /// - `endingAt`: an end the user chose in answer to a question (the gap's start, or a
    ///   time for a long session); `nil` = now. Time after it is dropped.
    /// - `keepsLongSession`: the user answered "Keep" to `.longSession`.
    ///
    /// Throws `.gap` if the timer runs with an unanswered gap and no end was chosen, and
    /// `.longSession` if the result is longer than the threshold and not confirmed.
    public func stop(
        at now: Date, endingAt chosenEnd: Date? = nil, keepsLongSession: Bool = false,
        sessionID: SessionID = SessionID()
    ) throws(TimerQuestion) -> TimerStopResult {
        if chosenEnd == nil, let since = gapStart(at: now) { throw .gap(since: since) }
        let end = min(chosenEnd ?? now, now)
        let kept = intervals(at: now).compactMap { interval -> DateInterval? in
            guard interval.start < end else { return nil }
            return DateInterval(start: interval.start, end: min(interval.end, end))
        }
        let duration = kept.reduce(0) { $0 + $1.duration }
        if duration > TimerRules.longSessionThreshold, !keepsLongSession {
            throw .longSession(suggestedEnd: Self.moment(reaching: TimerRules.longSessionThreshold, in: kept))
        }
        guard duration >= TimerRules.minimumSession else { return .tooShort(duration) }
        return .saved(StudySession(
            id: sessionID, subjectID: subjectID, pinnedAssessmentID: pinnedAssessmentID, intervals: kept,
            source: .timer))
    }

    /// The moment at which `intervals` add up to `target` studied time.
    static func moment(reaching target: TimeInterval, in intervals: [DateInterval]) -> Date {
        var remaining = target
        for interval in intervals {
            if interval.duration >= remaining { return interval.start.addingTimeInterval(remaining) }
            remaining -= interval.duration
        }
        return intervals.last?.end ?? Date(timeIntervalSinceReferenceDate: 0)
    }
}
