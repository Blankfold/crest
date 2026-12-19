import Foundation
@testable import SteadyCore

/// Builds Abitur BW plans and values for tests: catalog subjects with points per half-year.
struct AbiturBWFixture {
    typealias K = AbiturBWKeys.Subject
    typealias L = AbiturBWKeys.Level

    var subjects: [AbiturBWPlan.Subject] = []
    var coursePoints: [AbiturBWCourse: Int] = [:]
    var exams: [SubjectID: AbiturBWExamParts] = [:]
    var oralSubjects: [SubjectID] = []
    var bll: BesondereLernleistung?
    private var ids: [String: SubjectID] = [:]

    /// Adds catalog subject `key` at `level`, with `points` for half-years 1…4 (`nil`: not taken).
    @discardableResult
    mutating func add(_ key: String, _ level: String, _ points: [Int?]) -> SubjectID {
        let id = SubjectID()
        var levels: [Int: String] = [:]
        for (offset, value) in points.enumerated() {
            guard let value else { continue }
            levels[offset + 1] = level
            coursePoints[AbiturBWCourse(id, halfYear: offset + 1)] = value
        }
        let tags = AbiturBWProfile().catalogEntry(key)?.tags ?? []
        subjects.append(AbiturBWPlan.Subject(id: id, catalogKey: key, tags: tags, levels: levels))
        ids[key] = id
        return id
    }

    subscript(key: String) -> SubjectID {
        guard let id = ids[key] else { preconditionFailure("No subject \(key) in the fixture") }
        return id
    }

    func course(_ key: String, _ halfYear: Int) -> AbiturBWCourse {
        AbiturBWCourse(self[key], halfYear: halfYear)
    }

    mutating func setPoints(_ key: String, _ halfYear: Int, _ points: Int) {
        coursePoints[course(key, halfYear)] = points
    }

    mutating func exam(_ key: String, _ parts: AbiturBWExamParts) {
        exams[self[key]] = parts
    }

    mutating func orals(_ keys: String...) {
        oralSubjects = keys.map { self[$0] }
    }

    var plan: AbiturBWPlan {
        AbiturBWPlan(subjects: subjects, oralSubjects: oralSubjects, besondereLernleistung: bll)
    }

    var values: AbiturBWValues {
        AbiturBWValues(coursePoints: coursePoints, exams: exams)
    }

    func calculate() throws(AbiturBWCalculationError) -> AbiturBWOutcome {
        try AbiturBWCalculator.calculate(plan, values: values)
    }

    func setupIssues() -> [SetupIssue] {
        AbiturBWSetup.issues(plan)
    }

    // MARK: Fixtures (PLAN §6.6)

    /// F1, Zeugnis Muster (LF28 p.52).
    static func f1() -> AbiturBWFixture {
        var f = AbiturBWFixture()
        f.add(K.deutsch, L.leistungsfach, [11, 9, 11, 10])
        f.add(K.physik, L.leistungsfach, [13, 11, 11, 12])
        f.add(K.sport, L.leistungsfach, [10, 9, 9, 10])
        f.add(K.englisch, L.basisfach, [8, 9, 9, 8])
        f.add(K.musik, L.basisfach, [8, 9, 7, 7])
        f.add(K.geschichte, L.basisfach, [11, 9, 10, 12])
        f.add(K.gemeinschaftskunde, L.basisfach, [9, nil, nil, 5])
        f.add(K.geographie, L.basisfach, [nil, 8, 6, nil])
        f.add(K.religionEv, L.basisfach, [9, 9, 10, 10])
        f.add(K.mathematik, L.basisfach, [7, 6, 5, 6])
        f.add(K.biologie, L.basisfach, [9, 10, 7, 9])
        f.add(K.literaturTheater, L.wahlbereich, [10, 10, 9, 9])
        f.orals(K.mathematik, K.geschichte)
        f.exam(K.deutsch, AbiturBWExamParts(written: 10, oralAdditional: 11))
        f.exam(K.physik, AbiturBWExamParts(written: 11))
        f.exam(K.sport, AbiturBWExamParts(written: 10, practical: 10))
        f.exam(K.mathematik, AbiturBWExamParts(oral: 7))
        f.exam(K.geschichte, AbiturBWExamParts(oral: 10))
        return f
    }

    /// F2, an invented setup with LF Gemeinschaftskunde (structure only; values come with M4).
    static func f2Structure() -> AbiturBWFixture {
        var f = AbiturBWFixture()
        let all: [Int?] = [8, 8, 8, 8]
        f.add(K.deutsch, L.leistungsfach, all)
        f.add(K.chemie, L.leistungsfach, all)
        f.add(K.gemeinschaftskunde, L.leistungsfach, all)
        f.add(K.mathematik, L.basisfach, all)
        f.add(K.franzoesisch, L.basisfach, all)
        f.add(K.informatik, L.basisfach, all)
        f.add(K.geschichte, L.basisfach, all)
        f.add(K.geographie, L.basisfach, [8, 8, nil, nil])
        f.add(K.religionEv, L.basisfach, all)
        f.add(K.sport, L.basisfach, all)
        f.add(K.musik, L.basisfach, all)
        f.add(K.astronomie, L.wahlbereich, [nil, nil, 8, 8])
        f.orals(K.mathematik, K.franzoesisch)
        return f
    }

    /// F3 (BLL cases): F1's values with Geschichte as Leistungsfach instead of Sport, and
    /// Mathematik + Englisch as oral subjects, so a BLL can replace Englisch (R-18).
    static func f3BLL() -> AbiturBWFixture {
        var f = AbiturBWFixture()
        f.add(K.deutsch, L.leistungsfach, [11, 9, 11, 10])
        f.add(K.geschichte, L.leistungsfach, [11, 9, 10, 12])
        f.add(K.physik, L.leistungsfach, [13, 11, 11, 12])
        f.add(K.englisch, L.basisfach, [8, 9, 9, 8])
        f.add(K.musik, L.basisfach, [8, 9, 7, 7])
        f.add(K.gemeinschaftskunde, L.basisfach, [9, nil, nil, 5])
        f.add(K.geographie, L.basisfach, [nil, 8, 6, nil])
        f.add(K.religionEv, L.basisfach, [9, 9, 10, 10])
        f.add(K.mathematik, L.basisfach, [7, 6, 5, 6])
        f.add(K.biologie, L.basisfach, [9, 10, 7, 9])
        f.add(K.sport, L.basisfach, [10, 9, 9, 10])
        f.add(K.literaturTheater, L.wahlbereich, [10, 10, 9, 9])
        f.orals(K.mathematik, K.englisch)
        f.exam(K.deutsch, AbiturBWExamParts(written: 10, oralAdditional: 11))   // 41
        f.exam(K.geschichte, AbiturBWExamParts(written: 10))                    // 40
        f.exam(K.physik, AbiturBWExamParts(written: 11))                        // 44
        f.exam(K.mathematik, AbiturBWExamParts(oral: 7))                        // 28
        f.exam(K.englisch, AbiturBWExamParts(oral: 9))                          // 36
        return f
    }
}

extension AbiturBWOutcome {
    /// The plan's courses that are not counted.
    func excluded(from plan: AbiturBWPlan) -> Set<AbiturBWCourse> {
        Set(plan.courses).subtracting(selection.counted.keys)
    }
}
