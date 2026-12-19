import Foundation

private typealias Level = AbiturBWKeys.Level
private typealias Tag = AbiturBWKeys.Tag
private typealias Rules = AbiturBWRules
private typealias Reason = AbiturBWCountReason

// MARK: - R-06 composition

/// The ways to meet R-06 for one set of oral exam subjects: each option is the set of courses
/// that must count, with the reason for each. Empty options and the unmet requirements if R-06
/// can't be met at all.
struct AbiturBWMandatorySets {
    var options: [[AbiturBWCourse: AbiturBWCountReason]]
    var unmet: [AbiturBWRequirement]
}

enum AbiturBWRequirements {
    /// Builds every way to meet R-06 (LF28 p.12–13, AGVO18 §17(1)):
    /// 1. all Leistungsfach courses;
    /// 2. Deutsch, Mathematik, Geschichte in all four half-years; one foreign language begun by
    ///    Klasse 8 and one natural science in all four half-years; the compulsory Geographie and
    ///    Gemeinschaftskunde courses (R-08, V-09); two courses of Bildende Kunst or Musik (R-07);
    /// 3. all courses of the oral exam subjects;
    /// 4. two foreign languages, two natural sciences, or a natural science plus NwT/Informatik,
    ///    each in all four half-years (V-10, V-15).
    ///
    /// Where a requirement leaves a choice *within* a subject (which two Kunst/Musik courses,
    /// which Geographie course with Leistungsfach Wirtschaft), only the best courses by `points`
    /// are taken (ties: earlier half-year; without points: the earliest). Any other choice
    /// can only lower the total or add courses below 5, because the remaining courses of that
    /// subject stay available for the free slots. Choices *between* subjects are all listed.
    static func mandatorySets(
        _ plan: AbiturBWPlan, oralExamSubjects: [SubjectID], points: [AbiturBWCourse: Int]?
    ) -> AbiturBWMandatorySets {
        var base: [AbiturBWCourse: Reason] = [:]
        var unmet: [AbiturBWRequirement] = []

        merge(&base, plan.leistungsfaecher.flatMap(\.courses), .leistungsfach)
        let fixedSubjects: [(String, Reason, AbiturBWRequirement)] = [
            (Tag.deutsch, .deutsch, .deutsch), (Tag.mathematik, .mathematik, .mathematik),
            (Tag.geschichte, .geschichte, .geschichte),
        ]
        for (tag, reason, requirement) in fixedSubjects {
            if let subject = plan.subjects.first(where: { $0.has(tag) && $0.isTakenInAllHalfYears }) {
                merge(&base, subject.courses, reason)
            } else {
                unmet.append(requirement)
            }
        }
        let geoGK = Rules.geoGKRequirement(plan)
        merge(&base, geoGK.compulsory, .geographieGemeinschaftskunde)
        for id in oralExamSubjects {
            if let subject = plan.subject(id) { merge(&base, subject.courses, .oralExamSubject) }
        }

        let full = plan.subjects.filter(\.isTakenInAllHalfYears)
        let languages = full.filter { $0.has(Tag.fremdsprache) }
        let sciences = full.filter { $0.has(Tag.naturwissenschaft) }
        let pairLanguages = full.filter(Rules.countsAsForeignLanguageForPair)
        let secondSciences = full.filter(Rules.countsAsSecondScience)
        var pairs: [[AbiturBWPlan.Subject]] = []
        for (index, first) in pairLanguages.enumerated() {
            for second in pairLanguages.dropFirst(index + 1) { pairs.append([first, second]) }
        }
        for (index, first) in sciences.enumerated() {
            for second in sciences.dropFirst(index + 1) { pairs.append([first, second]) }
        }
        for first in sciences {
            for second in secondSciences { pairs.append([first, second]) }
        }
        let kunstMusik = plan.subjects.filter {
            $0.has(Tag.kunstMusik) && $0.courses.count >= Rules.kunstMusikCourseCount
        }
        if languages.isEmpty { unmet.append(.foreignLanguage) }
        if sciences.isEmpty { unmet.append(.naturalScience) }
        if pairs.isEmpty { unmet.append(.secondForeignLanguageOrScience) }
        if kunstMusik.isEmpty { unmet.append(.kunstMusik) }
        guard unmet.isEmpty else { return AbiturBWMandatorySets(options: [], unmet: unmet) }

        func best(_ courses: [AbiturBWCourse], _ count: Int) -> [AbiturBWCourse] {
            Array(courses.sorted {
                let (a, b) = (points?[$0] ?? 0, points?[$1] ?? 0)
                return a != b ? a > b : $0.halfYear < $1.halfYear
            }.prefix(count))
        }

        var options: [[AbiturBWCourse: Reason]] = []
        var seen: Set<Set<AbiturBWCourse>> = []
        for language in languages {
            for science in sciences {
                for pair in pairs {
                    var option = base
                    merge(&option, language.courses, .foreignLanguage)
                    merge(&option, science.courses, .naturalScience)
                    for subject in pair { merge(&option, subject.courses, .secondForeignLanguageOrScience) }

                    let kunstMusikMet = kunstMusik.contains { subject in
                        subject.courses.filter { option[$0] != nil }.count >= Rules.kunstMusikCourseCount
                    }
                    let kunstMusikChoices = kunstMusikMet
                        ? [[]] : kunstMusik.map { best($0.courses, Rules.kunstMusikCourseCount) }
                    let geoMet = geoGK.oneOf.isEmpty || geoGK.oneOf.contains { option[$0] != nil }
                    let geoChoice = geoMet ? [] : best(geoGK.oneOf, 1)

                    for kunstMusikCourses in kunstMusikChoices {
                        var complete = option
                        merge(&complete, kunstMusikCourses, .kunstMusik)
                        merge(&complete, geoChoice, .geographieGemeinschaftskunde)
                        if seen.insert(Set(complete.keys)).inserted { options.append(complete) }
                    }
                }
            }
        }
        return AbiturBWMandatorySets(options: options, unmet: [])
    }

    /// Adds `courses` with `reason`; a course already present keeps the earlier R-06 reason.
    private static func merge(
        _ set: inout [AbiturBWCourse: Reason], _ courses: [AbiturBWCourse], _ reason: Reason
    ) {
        for course in courses { set[course] = min(set[course] ?? reason, reason) }
    }
}

// MARK: - Outcome

/// The best legal Gesamtqualifikation for a plan and its values (PLAN §6.5).
public struct AbiturBWOutcome: Sendable, Equatable {
    public enum BLLPlacement: Sendable, Hashable {
        /// There is no BLL.
        case none
        case notCounted
        /// As two courses in Block I (R-11).
        case blockI
        /// As an exam subject in Block II (R-18), in place of the oral subject `replacing`;
        /// `nil` if it fills a slot no oral subject has been chosen for.
        case blockII(replacing: SubjectID?)
    }

    public var selection: AbiturBWSelection
    public var bllPlacement: BLLPlacement
    public var blockI: AbiturBWBlockIResult
    /// `nil` while fewer than five exam subjects are chosen.
    public var blockII: AbiturBWBlockIIResult?

    /// E_I + E_II (R-21); `nil` without Block II.
    public var total: Int? { blockII.map { blockI.result + $0.result } }

    /// The Durchschnittsnote (R-21), e.g. 5/2 for 2,5; `nil` without a total or below 300.
    public var finalGrade: Rational? { total.flatMap { AbiturBWRules.finalGrade(totalPoints: $0) } }

    public var checks: [AbiturBWCheck] { blockI.checks + (blockII?.checks ?? []) }

    /// Both blocks are complete and pass. The blocks don't compensate each other (R-20).
    public var passed: Bool { blockII != nil && checks.allSatisfy(\.passed) }

    public func check(_ id: AbiturBWCheck.ID) -> AbiturBWCheck? { checks.first { $0.id == id } }
}

// MARK: - Optimizer

/// The Block I optimizer (PLAN §6.5, D-05).
public enum AbiturBWCalculator {
    /// The best legal choice of counted courses, doubled Leistungsfächer and BLL placement:
    /// the highest E_I + E_II that passes every check; if none passes, the highest total, with
    /// the failing checks. Ties keep the first option in a fixed order, so results are
    /// deterministic.
    ///
    /// For each BLL placement and each way to meet R-06, the free slots are filled with the
    /// highest remaining courses (ties: earlier half-year, then subject order; §6.5's "prefer
    /// ≥ 5 points" can't separate courses with equal points). Filling with the highest courses
    /// gives both the highest total and the fewest courses below 5 (or with 0) for that
    /// option, so only the options themselves need comparing.
    ///
    /// Needs every course value, the exam parts of every chosen exam subject and, if the BLL
    /// may count, all its parts. With `examsMayBeIncomplete`, missing exam parts leave Block II
    /// open (`nil`) instead of failing, and the choice rests on Block I alone; an automatic BLL
    /// placement then isn't tried in Block II, whose result can't be compared yet (M4).
    public static func calculate(
        _ plan: AbiturBWPlan, values: AbiturBWValues, examsMayBeIncomplete: Bool = false
    ) throws(AbiturBWCalculationError) -> AbiturBWOutcome {
        let leistungsfaecher = plan.leistungsfaecher
        guard leistungsfaecher.count == Rules.leistungsfachCount,
            leistungsfaecher.allSatisfy({
                $0.courses(at: Level.leistungsfach).count == Rules.fullSubjectCourseCount
            })
        else { throw .leistungsfaecher }
        let oralIDs = plan.uniqueOralSubjects
        let orals = oralIDs.compactMap(plan.subject)
        guard orals.count == oralIDs.count, orals.count <= Rules.oralExamSubjectCount,
            !orals.contains(where: \.isLeistungsfach)
        else { throw .invalidExamSubjects }

        let courses = plan.courses
        try AbiturBWBlockI.validate(values.coursePoints, for: courses)

        let roles = leistungsfaecher.map { ($0, AbiturBWExamRole.written) } + orals.map { ($0, .oral) }
        let examsComplete = roles.allSatisfy { subject, role in
            AbiturBWBlockII.requiredParts(of: subject, as: role).allSatisfy { values.exams[subject.id]?[$0] != nil }
        }
        var written: [AbiturBWExamSubjectResult] = []
        var oral: [AbiturBWExamSubjectResult] = []
        if examsComplete || !examsMayBeIncomplete {
            for subject in leistungsfaecher {
                let points = try AbiturBWBlockII.result(of: subject, as: .written, parts: values.exams[subject.id])
                written.append(AbiturBWExamSubjectResult(subjectID: subject.id, role: .written, points: points))
            }
            for subject in orals {
                let points = try AbiturBWBlockII.result(of: subject, as: .oral, parts: values.exams[subject.id])
                oral.append(AbiturBWExamSubjectResult(subjectID: subject.id, role: .oral, points: points))
            }
        }
        let bllNote = plan.besondereLernleistung.flatMap(Rules.bllGesamtnote)
        let placements = try placements(plan: plan, bllNote: bllNote, examSubjects: leistungsfaecher + orals,
                                        orals: orals, examsKnown: examsComplete)

        // Free-slot order: points descending, then earlier half-year, then subject order.
        let freeOrder = courses.enumerated().sorted { lhs, rhs in
            let (a, b) = (values.coursePoints[lhs.element] ?? 0, values.coursePoints[rhs.element] ?? 0)
            if a != b { return a > b }
            if lhs.element.halfYear != rhs.element.halfYear { return lhs.element.halfYear < rhs.element.halfYear }
            return lhs.offset < rhs.offset
        }.map(\.element)
        let ids = leistungsfaecher.map(\.id)
        let doublings: [Set<SubjectID>] = [[ids[0], ids[1]], [ids[0], ids[2]], [ids[1], ids[2]]]

        var best: AbiturBWOutcome?
        var unmet: [AbiturBWRequirement] = []
        func note(_ requirement: AbiturBWRequirement) {
            if !unmet.contains(requirement) { unmet.append(requirement) }
        }

        for placement in placements {
            var replaced: SubjectID?
            if case .blockII(let subject) = placement { replaced = subject }
            var blockII: AbiturBWBlockIIResult?
            if examsComplete {
                var examSubjects = written + oral.filter { $0.subjectID != replaced }
                if case .blockII = placement, let bllNote {
                    examSubjects.append(AbiturBWExamSubjectResult(
                        subjectID: nil, role: .besondereLernleistung,
                        points: AbiturBWBlockII.bllResult(gesamtnote: bllNote)))
                }
                if examSubjects.count == Rules.examSubjectCount {
                    blockII = AbiturBWBlockII.evaluate(examSubjects)
                }
            }

            let includesBLL = placement == .blockI
            let slots = Rules.countedCourseCount - (includesBLL ? Rules.bllCourseCount : 0)
            let sets = AbiturBWRequirements.mandatorySets(
                plan, oralExamSubjects: orals.map(\.id).filter { $0 != replaced }, points: values.coursePoints)
            sets.unmet.forEach(note)

            for mandatory in sets.options {
                guard mandatory.count <= slots else {
                    note(.tooManyMandatoryCourses)
                    continue
                }
                var counted = mandatory
                var open = slots - mandatory.count
                for course in freeOrder where open > 0 && counted[course] == nil {
                    counted[course] = .free
                    open -= 1
                }
                guard open == 0 else {
                    note(.notEnoughCourses)
                    continue
                }
                for doubled in doublings {
                    let selection = AbiturBWSelection(counted: counted, doubled: doubled, includesBLL: includesBLL)
                    let blockI = try AbiturBWBlockI.evaluate(selection, plan: plan, coursePoints: values.coursePoints)
                    let outcome = AbiturBWOutcome(
                        selection: selection, bllPlacement: placement, blockI: blockI, blockII: blockII)
                    if let current = best, rank(outcome) <= rank(current) { continue }
                    best = outcome
                }
            }
        }
        guard let best else { throw .noLegalSelection(unmet) }
        return best
    }

    /// Passing first, then the highest total of the blocks there are.
    private static func rank(_ outcome: AbiturBWOutcome) -> (Int, Int) {
        let passes = outcome.blockI.passed && (outcome.blockII?.passed ?? true)
        return (passes ? 1 : 0, outcome.blockI.result + (outcome.blockII?.result ?? 0))
    }

    /// The BLL placements to try (R-11, R-18, §6.5). `automatic` tries Block II only in place
    /// of one of two chosen oral subjects, and only when the exam results are known; otherwise
    /// Block II is open and placing the BLL there would compare unlike totals.
    private static func placements(
        plan: AbiturBWPlan, bllNote: Int?, examSubjects: [AbiturBWPlan.Subject],
        orals: [AbiturBWPlan.Subject], examsKnown: Bool
    ) throws(AbiturBWCalculationError) -> [AbiturBWOutcome.BLLPlacement] {
        guard let bll = plan.besondereLernleistung else { return [.none] }
        let replacing: [AbiturBWOutcome.BLLPlacement] = orals.count == Rules.oralExamSubjectCount
            ? orals.filter { Rules.canBLLReplace($0, among: examSubjects) }.map { .blockII(replacing: $0.id) }
            : [.blockII(replacing: nil)]
        if bll.placement == .notCounted { return [.notCounted] }
        guard bllNote != nil else { throw .incompleteBesondereLernleistung }
        switch bll.placement {
        case .notCounted:
            return [.notCounted]
        case .blockI:
            return [.blockI]
        case .blockII:
            guard !replacing.isEmpty else { throw .noLegalSelection([.bllCannotReplaceOralSubject]) }
            return replacing
        case .automatic:
            let blockII = examsKnown && orals.count == Rules.oralExamSubjectCount ? replacing : []
            return [.notCounted, .blockI] + blockII
        }
    }
}
