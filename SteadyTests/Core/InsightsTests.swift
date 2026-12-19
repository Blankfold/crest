import Foundation
import Testing
@testable import SteadyCore

@Suite("Insights: eligibility, summary and median split (M10)")
struct InsightsTests {
    private let calendar = Calendar.gregorian("Europe/Berlin")
    private let profile = TestGrades16Profile()
    private var kind: String { profile.assessmentKinds[0].key }

    /// Tracking began on 1 Aug 2026; one subject unless more are asked for.
    private func workspace(subjects: Int = 1) -> Workspace {
        var workspace = profile.makeWorkspace(trackingStartedAt: calendar.date(2026, 8, 1, 9))
        workspace.subjects = (1...subjects).map { Subject(name: "S\($0)") }
        return workspace
    }

    private func exam(
        _ subject: Subject, _ date: Date, grade: Int? = 2, target: Bool = true, excluded: Bool = false,
        cancelled: Bool = false
    ) -> Assessment {
        Assessment(
            subjectID: subject.id, kindKey: kind, date: calendar.noon(of: date),
            grade: grade.map { .integer($0) }, isStudyTarget: target, excludedFromInsights: excluded,
            isCancelled: cancelled)
    }

    private func study(_ subject: Subject, before day: Date, hours: Double) -> StudySession {
        let start = calendar.date(byAdding: .day, value: -1, to: calendar.noon(of: day))!
        return StudySession(
            subjectID: subject.id, intervals: [DateInterval(start: start, duration: hours * 3600)], source: .manual)
    }

    private func points(_ workspace: Workspace) -> [InsightsPoint] {
        InsightsEligibility.points(workspace, scale: profile.scale, calendar: calendar)
    }

    // MARK: Eligibility (§8)

    @Test("A graded, counted exam with time before it is eligible, with its study time and result")
    func eligible() {
        var w = workspace()
        let s = w.subjects[0]
        let e = exam(s, calendar.date(2026, 9, 10), grade: 2)
        w.assessments = [e]
        w.sessions = [study(s, before: e.date, hours: 2.5)]
        let result = points(w)
        #expect(result.count == 1)
        #expect(result[0].id == e.id)
        #expect(result[0].studyTime == 9000)
        #expect(result[0].studyHours == 2.5)
        // Grade 2 on a 1–6 scale where lower is better.
        #expect(abs(result[0].result - 0.8) < 1e-12)
    }

    @Test("Ungraded, excluded, cancelled, not a study target and invalid grades are not eligible")
    func notEligible() {
        var w = workspace()
        let s = w.subjects[0]
        w.assessments = [
            exam(s, calendar.date(2026, 9, 10), grade: nil),
            exam(s, calendar.date(2026, 9, 11), excluded: true),
            exam(s, calendar.date(2026, 9, 12), cancelled: true),
            exam(s, calendar.date(2026, 9, 13), target: false),
            exam(s, calendar.date(2026, 9, 14), grade: 7),
        ]
        #expect(points(w).isEmpty)
    }

    @Test("The first 14 days of tracking are out: day 13 no, day 14 yes")
    func warmUp() {
        var w = workspace()
        let s = w.subjects[0]
        let day13 = exam(s, calendar.date(2026, 8, 14))
        w.assessments = [day13]
        #expect(points(w).isEmpty)
        w.assessments = [exam(s, calendar.date(2026, 8, 15))]
        #expect(points(w).count == 1)
        // Counted in calendar days, not 24-hour blocks: tracking started at 09:00.
        w.trackingStartedAt = calendar.date(2026, 8, 1, 23, 30)
        w.assessments = [exam(s, calendar.date(2026, 8, 15))]
        #expect(points(w).count == 1)
    }

    @Test("A window that began before tracking is out: the exam after a pre-tracking exam")
    func windowBeforeTracking() {
        var w = workspace()
        let s = w.subjects[0]
        let old = exam(s, calendar.date(2026, 7, 10))
        let first = exam(s, calendar.date(2026, 9, 10))
        let second = exam(s, calendar.date(2026, 10, 10))
        w.assessments = [second, first, old]
        // `first` began after `old`, which was before tracking: its window started before.
        #expect(points(w).map(\.id) == [second.id])
    }

    @Test("The previous exam is the same subject's; an ungraded or excluded one still starts the window")
    func windowSameSubject() {
        var w = workspace(subjects: 2)
        let (a, b) = (w.subjects[0], w.subjects[1])
        let oldA = exam(a, calendar.date(2026, 7, 10))
        let examB = exam(b, calendar.date(2026, 9, 10))
        let examA = exam(a, calendar.date(2026, 9, 12))
        w.assessments = [oldA, examB, examA]
        // `b`'s window starts at tracking even though `a` had an earlier exam.
        #expect(points(w).map(\.id) == [examB.id])
        // An excluded earlier exam still ends the previous window, so this one is complete.
        let noGrade = exam(b, calendar.date(2026, 9, 20), grade: nil)
        let after = exam(b, calendar.date(2026, 9, 30))
        w.assessments = [examB, noGrade, after]
        #expect(points(w).map(\.id) == [examB.id, after.id])
    }

    @Test("Study time follows attribution: pinned sessions, later sessions and moved exams")
    func attribution() {
        var w = workspace()
        let s = w.subjects[0]
        let first = exam(s, calendar.date(2026, 9, 10))
        let second = exam(s, calendar.date(2026, 9, 20))
        w.assessments = [first, second]
        var pinned = study(s, before: first.date, hours: 1)
        pinned.pinnedAssessmentID = second.id
        w.sessions = [study(s, before: first.date, hours: 2), pinned, study(s, before: second.date, hours: 3)]
        let result = points(w)
        #expect(result.map(\.studyHours) == [2, 4])
        // Moving the first exam later moves the 2 + 3 hours' attribution with it.
        w.assessments[0].date = calendar.noon(of: calendar.date(2026, 9, 25))
        let moved = points(w)
        #expect(moved.map(\.id) == [second.id, first.id])
    }

    // MARK: Summary and thresholds (§8)

    /// n exams in one subject, an exam each week from 1 Sep, with `hours[i]` studied before it.
    private func series(hours: [Double], grades: [Int]) -> [InsightsPoint] {
        var w = workspace()
        let s = w.subjects[0]
        for (i, (h, g)) in zip(hours, grades).enumerated() {
            let day = calendar.date(byAdding: .day, value: i * 7, to: calendar.date(2026, 9, 1))!
            w.assessments.append(exam(s, day, grade: g))
            if h > 0 { w.sessions.append(study(s, before: day, hours: h)) }
        }
        return points(w)
    }

    @Test("Seven eligible exams: nothing but 'not enough data'; eight: a finding")
    func threshold() {
        let seven = series(hours: [1, 2, 3, 4, 5, 6, 7], grades: [6, 5, 4, 3, 2, 1, 1])
        #expect(InsightsSummary(points: seven) == .notEnoughData(count: 7, needed: 8))
        let eight = series(hours: [1, 2, 3, 4, 5, 6, 7, 8], grades: [6, 5, 4, 3, 2, 1, 1, 1])
        guard case .finding(let finding) = InsightsSummary(points: eight) else {
            Issue.record("expected a finding")
            return
        }
        #expect(finding.count == 8)
    }

    @Test("Seeded data matches the hand calculation: ρ, words and the median split")
    func handCalculation() throws {
        // Hours 1…8; grades 6,5,5,4,3,3,2,1 on a lower-is-better 1–6 scale, so results are
        // 0, .2, .2, .4, .6, .6, .8, 1. Ranks of hours: 1…8; of results: 1, 2.5, 2.5, 4, 5.5, 5.5, 7, 8.
        let data = series(hours: [1, 2, 3, 4, 5, 6, 7, 8], grades: [6, 5, 5, 4, 3, 3, 2, 1])
        #expect(data.map(\.result).map { ($0 * 10).rounded() / 10 } == [0, 0.2, 0.2, 0.4, 0.6, 0.6, 0.8, 1])
        guard case .finding(let finding) = InsightsSummary(points: data) else {
            Issue.record("expected a finding")
            return
        }
        #expect(abs(finding.rho - 0.9880235200593538) < 1e-12)
        #expect(finding.strength == .clear)
        #expect(finding.direction == .positive)
        // Median 4.5 h: above = 5…8 h (results .6, .6, .8, 1 → mean .75), at or below = 1…4 h (mean .2).
        let split = try #require(finding.split)
        #expect(split.medianStudyTime == 4.5 * 3600)
        #expect(split.above.count == 4)
        #expect(abs(split.above.meanResult - 0.75) < 1e-12)
        #expect(split.atOrBelow.count == 4)
        #expect(abs(split.atOrBelow.meanResult - 0.2) < 1e-12)
    }

    @Test("More study time with worse results reads as a negative direction")
    func negative() {
        let data = series(hours: [1, 2, 3, 4, 5, 6, 7, 8], grades: [1, 1, 2, 3, 3, 4, 5, 6])
        guard case .finding(let finding) = InsightsSummary(points: data) else { return }
        #expect(finding.direction == .negative)
        #expect(finding.strength == .clear)
    }

    @Test("Median split: odd count takes the middle one (it is 'at or below'); equal times give none")
    func medianSplit() throws {
        func point(_ hours: Double, _ result: Double) -> InsightsPoint {
            InsightsPoint(
                id: AssessmentID(), subjectID: SubjectID(), date: Date(), studyTime: hours * 3600,
                grade: .integer(1), result: result)
        }
        let odd = try #require(MedianSplit([point(1, 0), point(2, 0.5), point(3, 1)]))
        #expect(odd.medianStudyTime == 2 * 3600)
        #expect(odd.above.count == 1 && odd.atOrBelow.count == 2)
        #expect(abs(odd.atOrBelow.meanResult - 0.25) < 1e-12)
        #expect(MedianSplit([point(2, 0), point(2, 1), point(2, 0.5)]) == nil)
        #expect(MedianSplit([]) == nil)
    }

    // MARK: Scale helper

    @Test("numericValue inverts normalized, in both directions, and has none for symbols")
    func numericValue() throws {
        let points = try GradeScale(id: "p", domain: .integers(0...15), direction: .higherIsBetter)
        #expect(points.numericValue(atNormalized: 0) == 0)
        #expect(points.numericValue(atNormalized: 0.5) == 7.5)
        #expect(points.numericValue(atNormalized: 1) == 15)
        #expect(profile.scale.numericValue(atNormalized: 1) == 1)
        #expect(profile.scale.numericValue(atNormalized: 0) == 6)
        for value in profile.scale.values {
            let position = try #require(profile.scale.normalized(value))
            guard case .integer(let number) = value else { continue }
            #expect(abs(try #require(profile.scale.numericValue(atNormalized: position)) - Double(number)) < 1e-12)
        }
        let symbols = try GradeScale(id: "s", domain: .symbols(["F", "A"]), direction: .higherIsBetter)
        #expect(symbols.numericValue(atNormalized: 0.5) == nil)
    }
}
