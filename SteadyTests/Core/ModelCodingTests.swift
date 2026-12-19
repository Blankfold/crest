import Foundation
import Testing
@testable import SteadyCore

@Suite struct ModelCodingTests {
    // Binary fractions of a second, so milliseconds in the file reproduce the Date exactly.
    let t0 = Date(timeIntervalSince1970: 1_800_000_000.125)
    let minute: TimeInterval = 60

    func makeWorkspace() -> Workspace {
        let physics = Subject(name: "Physics", shortName: "Phys", catalogKey: "physics")
        let history = Subject(name: "History", isArchived: true)
        let term1 = Term(index: 1, name: "Term 1", start: t0, end: t0.addingTimeInterval(86_400 * 120))
        let term2 = Term(index: 2, name: "Term 2")
        let exam = Assessment(
            subjectID: physics.id, termID: term1.id, kindKey: "exam", title: "Mechanics",
            date: t0.addingTimeInterval(86_400 * 3), time: DateComponents(hour: 9, minute: 30),
            weight: Rational(3, 2)!, grade: .integer(11), isStudyTarget: true,
            excludedFromInsights: true, isCancelled: false)
        let upcoming = Assessment(
            subjectID: history.id, kindKey: "test", date: t0.addingTimeInterval(86_400 * 9),
            weight: nil, grade: nil, isStudyTarget: false, isCancelled: true)
        let session = StudySession(
            subjectID: physics.id, pinnedAssessmentID: exam.id,
            intervals: [
                DateInterval(start: t0, duration: 25 * minute),
                DateInterval(start: t0.addingTimeInterval(30 * minute), duration: 10 * minute),
            ],
            source: .timer, note: "Chapter 3")
        let manual = StudySession(
            subjectID: history.id, intervals: [DateInterval(start: t0, duration: 90 * minute)],
            source: .manual)
        return Workspace(
            profile: ProfileSelection(
                profileID: "test.profile", rulesetVersion: "v1", state: Data(#"{"stateVersion":1}"#.utf8)),
            subjects: [physics, history],
            terms: [term1, term2],
            enrollments: [
                Enrollment(subjectID: physics.id, termID: term1.id, levelKey: "advanced"),
                Enrollment(subjectID: history.id, termID: term2.id, levelKey: "basic"),
            ],
            assessments: [exam, upcoming],
            termResults: [
                TermResult(subjectID: physics.id, termID: term1.id, grade: .integer(12)),
                TermResult(subjectID: history.id, termID: term2.id, grade: .rational(Rational(7, 5)!)),
            ],
            sessions: [session, manual],
            trackingStartedAt: t0)
    }

    @Test func fullWorkspaceRoundTrips() throws {
        let workspace = makeWorkspace()
        let data = try JSONCoding.makeEncoder().encode(workspace)
        let decoded = try JSONCoding.makeDecoder().decode(Workspace.self, from: data)
        #expect(decoded == workspace)
        #expect(decoded.schemaVersion == Workspace.currentSchemaVersion)
    }

    @Test func encodingIsStableAndDeterministic() throws {
        let workspace = makeWorkspace()
        let first = try JSONCoding.makeEncoder().encode(workspace)
        let second = try JSONCoding.makeEncoder().encode(workspace)
        #expect(first == second)
        // Re-encoding what was decoded gives the same bytes.
        let decoded = try JSONCoding.makeDecoder().decode(Workspace.self, from: first)
        #expect(try JSONCoding.makeEncoder().encode(decoded) == first)
    }

    @Test func storedFormIsReadable() throws {
        let json = String(decoding: try JSONCoding.makeEncoder().encode(makeWorkspace()), as: UTF8.self)
        #expect(json.contains("\"schemaVersion\" : 1"))
        #expect(json.contains("\"2027-01-15T08:00:00.125Z\""))        // ISO-8601, UTC, milliseconds
        #expect(json.contains("\"source\" : \"timer\""))
        #expect(json.contains("\"n\" : 3"))                          // weight 3/2
    }

    @Test func emptyWorkspaceRoundTrips() throws {
        let empty = Workspace(
            profile: ProfileSelection(profileID: "p", rulesetVersion: "r", state: Data("{}".utf8)),
            trackingStartedAt: t0)
        let data = try JSONCoding.makeEncoder().encode(empty)
        #expect(try JSONCoding.makeDecoder().decode(Workspace.self, from: data) == empty)
    }

    @Test func runningTimerRoundTrips() throws {
        let subject = SubjectID()
        let running = RunningTimer(
            subjectID: subject, pinnedAssessmentID: AssessmentID(),
            intervals: [DateInterval(start: t0, duration: 600)],
            runningSince: t0.addingTimeInterval(900), lastHeartbeat: t0.addingTimeInterval(960))
        let paused = RunningTimer(subjectID: subject, runningSince: nil, lastHeartbeat: t0)
        for timer in [running, paused] {
            let data = try JSONCoding.makeEncoder().encode(timer)
            #expect(try JSONCoding.makeDecoder().decode(RunningTimer.self, from: data) == timer)
        }
    }

    @Test func sessionDurationSumsIntervalsWithoutPauses() {
        let session = StudySession(
            subjectID: SubjectID(),
            intervals: [
                DateInterval(start: t0, duration: 25 * minute),
                DateInterval(start: t0.addingTimeInterval(60 * minute), duration: 5 * minute),
            ],
            source: .timer)
        #expect(session.duration == 30 * minute)
        #expect(StudySession(subjectID: SubjectID(), intervals: [], source: .manual).duration == 0)
    }

    // MARK: Dates

    @Test func datesAreWrittenAsUTCMilliseconds() throws {
        let data = try JSONCoding.makeEncoder().encode(["d": t0])
        #expect(String(decoding: data, as: UTF8.self).contains("2027-01-15T08:00:00.125Z"))
    }

    @Test func decoderAcceptsWholeSecondDatesAndRejectsGarbage() throws {
        let decoder = JSONCoding.makeDecoder()
        let whole = try decoder.decode([String: Date].self, from: Data(#"{"d":"2027-01-15T08:00:00Z"}"#.utf8))
        #expect(whole["d"] == Date(timeIntervalSince1970: 1_800_000_000))
        #expect(throws: DecodingError.self) {
            try decoder.decode([String: Date].self, from: Data(#"{"d":"yesterday"}"#.utf8))
        }
    }

    // MARK: Identifiers

    @Test func identifiersEncodeAsBareUUIDStrings() throws {
        let id = SubjectID()
        struct Box: Codable { var id: SubjectID }
        let json = String(decoding: try JSONCoding.makeEncoder().encode(Box(id: id)), as: UTF8.self)
        #expect(json.contains("\"id\" : \"\(id.rawValue.uuidString)\""))
        #expect(try JSONCoding.makeDecoder().decode(Box.self, from: Data(json.utf8)).id == id)
    }

    @Test func identifiersAreUniqueAndOrdered() {
        let ids = (0..<100).map { _ in AssessmentID() }
        #expect(Set(ids).count == 100)
        #expect(ids.sorted() == ids.sorted(by: <))
        let uuid = UUID()
        #expect(SessionID(uuid) == SessionID(uuid))
    }

    @Test func modelsHaveSensibleDefaults() {
        let subject = Subject(name: "Maths")
        #expect(!subject.isArchived && subject.shortName == nil && subject.catalogKey == nil)
        let assessment = Assessment(subjectID: subject.id, kindKey: "exam", date: t0)
        #expect(assessment.isStudyTarget && !assessment.excludedFromInsights && !assessment.isCancelled)
        #expect(assessment.grade == nil && assessment.weight == nil && assessment.time == nil)
    }
}
