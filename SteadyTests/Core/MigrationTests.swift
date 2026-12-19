import Foundation
import Testing
@testable import SteadyCore

/// A fully populated schema-v1 workspace with fixed IDs and dates. `Fixtures/workspace-v1.json`
/// is its stored form; the file must never change (it stands for files users already have).
enum WorkspaceV1Fixture {
    static func id(_ n: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))!
    }

    static let t0 = Date(timeIntervalSince1970: 1_800_000_000.125)

    static var workspace: Workspace {
        let maths = Subject(id: SubjectID(id(1)), name: "Maths", shortName: "M", catalogKey: "maths")
        let history = Subject(id: SubjectID(id(2)), name: "History", isArchived: true)
        let term1 = Term(id: TermID(id(11)), index: 1, name: "Semester 1", start: t0,
                         end: t0.addingTimeInterval(86_400 * 120))
        let term2 = Term(id: TermID(id(12)), index: 2, name: "Semester 2")
        let exam = Assessment(
            id: AssessmentID(id(21)), subjectID: maths.id, termID: term1.id, kindKey: "exam",
            title: "Algebra", date: t0.addingTimeInterval(86_400 * 3),
            time: DateComponents(hour: 9, minute: 30), weight: Rational(3, 2)!, grade: .integer(2),
            isStudyTarget: true, excludedFromInsights: true, isCancelled: false)
        let quiz = Assessment(
            id: AssessmentID(id(22)), subjectID: history.id, kindKey: "quiz",
            date: t0.addingTimeInterval(86_400 * 9), isStudyTarget: false, isCancelled: true)
        return Workspace(
            schemaVersion: 1,
            profile: ProfileSelection(
                profileID: TestGrades16Profile.profileID, rulesetVersion: "v1",
                state: Data(#"{"stateVersion":1}"#.utf8)),
            subjects: [maths, history],
            terms: [term1, term2],
            enrollments: [
                Enrollment(subjectID: maths.id, termID: term1.id, levelKey: "standard"),
                Enrollment(subjectID: history.id, termID: term2.id, levelKey: "standard"),
            ],
            assessments: [exam, quiz],
            termResults: [TermResult(subjectID: maths.id, termID: term1.id, grade: .integer(3))],
            sessions: [
                StudySession(
                    id: SessionID(id(31)), subjectID: maths.id, pinnedAssessmentID: exam.id,
                    intervals: [
                        DateInterval(start: t0, duration: 1500),
                        DateInterval(start: t0.addingTimeInterval(1800), duration: 600),
                    ],
                    source: .timer, note: "Chapter 3"),
                StudySession(
                    id: SessionID(id(32)), subjectID: history.id,
                    intervals: [DateInterval(start: t0, duration: 5400)], source: .manual),
            ],
            trackingStartedAt: t0)
    }
}

@Suite struct MigrationTests {
    let codec = DocumentCodec(registry: .testOnly)

    @Test func storedV1FixtureMigratesToItselfAndDecodes() throws {
        let data = try Fixtures.data("workspace-v1")
        let tree = try JSONValue(data: data)
        #expect(try Migrations.migrate(tree, to: 1) == tree)
        #expect(try codec.decode(data) == WorkspaceV1Fixture.workspace)
    }

    /// If this fails, the stored schema changed: bump `Workspace.currentSchemaVersion` and add
    /// a migration step instead of editing the fixture.
    @Test func currentEncodingStillMatchesTheV1Fixture() throws {
        #expect(Workspace.currentSchemaVersion == 1)
        let encoded = try codec.encode(WorkspaceV1Fixture.workspace)
        #expect(String(decoding: encoded, as: UTF8.self)
                == String(decoding: try Fixtures.data("workspace-v1"), as: UTF8.self))
    }

    @Test func stepsRunInOrderAndSetTheVersion() throws {
        let steps: [Int: Migrations.Step] = [
            1: { root in root["renamed"] = root.removeValue(forKey: "old") },
            2: { root in root["added"] = .bool(true) },
        ]
        let v1: JSONValue = .object(["schemaVersion": .integer(1), "old": .string("x")])
        let v3 = try Migrations.migrate(v1, to: 3, steps: steps)
        #expect(v3 == .object([
            "schemaVersion": .integer(3), "renamed": .string("x"), "added": .bool(true),
        ]))
        // Starting in the middle runs only the remaining steps.
        let v2: JSONValue = .object(["schemaVersion": .integer(2)])
        #expect(try Migrations.migrate(v2, to: 3, steps: steps)
                == .object(["schemaVersion": .integer(3), "added": .bool(true)]))
    }

    @Test func missingOrFailingStepsAndNonDocumentsAreReported() {
        struct Boom: Error {}
        let v1: JSONValue = .object(["schemaVersion": .integer(1)])
        #expect(throws: Migrations.Failure.missingStep(from: 1)) {
            try Migrations.migrate(v1, to: 2, steps: [:])
        }
        #expect(throws: Migrations.Failure.stepFailed(from: 1)) {
            try Migrations.migrate(v1, to: 2, steps: [1: { _ in throw Boom() }])
        }
        #expect(throws: Migrations.Failure.notADocument) { try Migrations.migrate(.array([]), to: 1) }
        #expect(throws: Migrations.Failure.notADocument) {
            try Migrations.migrate(.object(["schemaVersion": .integer(2)]), to: 1)
        }
    }

    @Test func codecClassifiesProblems() throws {
        #expect(throws: DocumentProblem.unreadable) { try codec.decode(Data("{".utf8)) }
        #expect(throws: DocumentProblem.unreadable) { try codec.decode(Data(#"{"schemaVersion":1}"#.utf8)) }
        #expect(throws: DocumentProblem.unreadable) { try codec.decode(Data(#"{"schemaVersion":0}"#.utf8)) }
        #expect(throws: DocumentProblem.schemaTooNew(found: 2, supported: 1)) {
            try codec.decode(Data(#"{"schemaVersion":2}"#.utf8))
        }
        var unknown = WorkspaceV1Fixture.workspace
        unknown.profile.profileID = "somewhere.else"
        #expect(throws: DocumentProblem.unknownProfile(profileID: "somewhere.else", rulesetVersion: "v1")) {
            try codec.decode(try codec.encode(unknown))
        }
    }
}
