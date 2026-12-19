import Foundation

/// The Study Log editor's working copy of a session (PLAN §7.3): subject, intervals, an
/// optional pin to an exam, a note.
public struct SessionDraft: Sendable, Equatable, Identifiable {
    /// One block of studying. Unlike `DateInterval`, the end may be before the start while
    /// the user types; `problems` reports it.
    public struct Span: Sendable, Equatable, Identifiable {
        public var id = UUID()
        public var start: Date
        public var end: Date

        public init(start: Date, end: Date) {
            self.start = start
            self.end = end
        }
    }

    public enum Problem: Sendable, Equatable {
        case noTime
        /// The span with this index ends at or before it starts.
        case endsBeforeStart(Int)
        /// Two spans overlap.
        case overlapping
        /// Shorter than `TimerRules.minimumSession` in all.
        case tooShort
    }

    public let id: SessionID
    public let isNew: Bool
    public var subjectID: SubjectID
    public var pinnedAssessmentID: AssessmentID?
    public var spans: [Span]
    public var note: String
    private let source: StudySession.Source

    public init(editing session: StudySession) {
        id = session.id
        isNew = false
        subjectID = session.subjectID
        pinnedAssessmentID = session.pinnedAssessmentID
        spans = session.intervals.sorted { $0.start < $1.start }.map { Span(start: $0.start, end: $0.end) }
        note = session.note ?? ""
        source = session.source
    }

    /// A new manual session: the hour up to now, in whole minutes.
    public init(subjectID: SubjectID, clock: some Clock) {
        id = SessionID()
        isNew = true
        self.subjectID = subjectID
        let end = Self.wholeMinute(clock.now, calendar: clock.calendar)
        spans = [Span(start: end.addingTimeInterval(-3600), end: end)]
        note = ""
        source = .manual
    }

    /// Another subject: a pin to an exam goes with the old one.
    public mutating func setSubject(_ subject: SubjectID) {
        guard subject != subjectID else { return }
        subjectID = subject
        pinnedAssessmentID = nil
    }

    /// Adds half an hour after the last span.
    public mutating func addSpan() {
        let start = spans.map(\.end).max() ?? Date()
        spans.append(Span(start: start, end: start.addingTimeInterval(1800)))
    }

    public mutating func removeSpan(_ id: Span.ID) {
        spans.removeAll { $0.id == id }
    }

    public var problems: [Problem] {
        guard !spans.isEmpty else { return [.noTime] }
        var problems = spans.enumerated().filter { $0.element.end <= $0.element.start }.map { Problem.endsBeforeStart($0.offset) }
        guard problems.isEmpty else { return problems }
        let sorted = spans.sorted { $0.start < $1.start }
        if zip(sorted, sorted.dropFirst()).contains(where: { $1.start < $0.end }) { problems.append(.overlapping) }
        if duration < TimerRules.minimumSession { problems.append(.tooShort) }
        return problems
    }

    public var canSave: Bool { problems.isEmpty }

    /// Studied time of the valid spans.
    public var duration: TimeInterval {
        spans.reduce(0) { $0 + max(0, $1.end.timeIntervalSince($1.start)) }
    }

    /// The session to store, `nil` while there are problems. Spans in time order, an empty
    /// note as none.
    public func result() -> StudySession? {
        guard canSave else { return nil }
        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        return StudySession(
            id: id, subjectID: subjectID, pinnedAssessmentID: pinnedAssessmentID,
            intervals: spans.sorted { $0.start < $1.start }.map { DateInterval(start: $0.start, end: $0.end) },
            source: source, note: note.isEmpty ? nil : note)
    }

    static func wholeMinute(_ date: Date, calendar: Calendar) -> Date {
        calendar.dateInterval(of: .minute, for: date)?.start ?? date
    }
}
