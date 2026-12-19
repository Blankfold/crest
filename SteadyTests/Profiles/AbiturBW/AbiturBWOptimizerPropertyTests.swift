import Foundation
import Testing
@testable import SteadyCore

/// F4 (PLAN §6.5, §6.6): the optimizer against an exhaustive search over every set of counted
/// courses, on random small setups with a fixed seed.
///
/// The exhaustive search reads R-06 and R-08 on its own (as a predicate on a set of courses,
/// with bit masks), instead of building mandatory sets like the optimizer. It shares the exam
/// formulas, the BLL Gesamtnote, R-18's replacement rule and the rounding of E_I, which have
/// their own tests.
@Suite struct AbiturBWOptimizerPropertyTests {
    typealias K = AbiturBWKeys.Subject
    typealias L = AbiturBWKeys.Level

    @Test func optimizerMatchesExhaustiveSearch() throws {
        var rng = SeededGenerator(seed: 0x5EAD_2028)
        var cases = 0, legal = 0, illegal = 0, passing = 0, withBLL = 0, bllCounted = 0
        var attempts = 0
        while cases < 600 && attempts < 20_000 {
            attempts += 1
            guard let fixture = Self.randomCase(&rng) else { continue }
            cases += 1
            if fixture.bll != nil { withBLL += 1 }
            let search = try ExhaustiveSearch(fixture)
            let expected = search.best()
            let result = Result { () throws(AbiturBWCalculationError) in try fixture.calculate() }
            switch result {
            case .success(let outcome):
                legal += 1
                if outcome.passed { passing += 1 }
                if outcome.bllPlacement != .none && outcome.bllPlacement != .notCounted { bllCounted += 1 }
                #expect(expected == ExhaustiveSearch.Rank(outcome), "case \(cases)")
                #expect(search.isLegal(outcome), "case \(cases): illegal selection")
                #expect(search.weightedPoints(of: outcome) == outcome.blockI.weightedPoints, "case \(cases)")
            case .failure(.noLegalSelection):
                illegal += 1
                #expect(expected == nil, "case \(cases): the exhaustive search found a legal set")
            case .failure(let error):
                Issue.record("case \(cases): unexpected \(error)")
            }
        }
        #expect(cases == 600)
        // The generator must exercise both outcomes and the BLL.
        #expect(legal >= 400 && illegal >= 10)
        #expect(passing >= 100 && legal - passing >= 50)
        #expect(withBLL >= 100 && bllCounted >= 30)
    }

    // MARK: Random setups

    /// A setup with 40…43 courses (40…41 with a BLL, so Block I with the BLL still has at most
    /// three courses left out), so the exhaustive search stays small.
    static func randomCase(_ rng: inout SeededGenerator) -> AbiturBWFixture? {
        var f = AbiturBWFixture()
        var used = Set<String>()
        var removable: [String] = []
        func chance(_ p: Double) -> Bool { Double.random(in: 0..<1, using: &rng) < p }
        func points() -> Int {
            let r = Int.random(in: 0..<100, using: &rng)
            if r < 1 { return 0 }
            if r < 9 { return Int.random(in: 1...4, using: &rng) }
            return Int.random(in: 5...15, using: &rng)
        }
        func add(_ key: String, _ level: String, _ halfYears: [Int] = [1, 2, 3, 4], removable canRemove: Bool = false) {
            guard used.insert(key).inserted else { return }
            f.add(key, level, (1...4).map { halfYears.contains($0) ? points() : nil })
            if canRemove { removable.append(key) }
        }
        func pick<T>(_ options: [T]) -> T { options[Int.random(in: 0..<options.count, using: &rng)] }

        let lfPool = [K.deutsch, K.mathematik, K.englisch, K.franzoesisch, K.physik, K.chemie, K.biologie,
                      K.geschichte, K.geographie, K.gemeinschaftskunde, K.wirtschaft, K.bildendeKunst, K.musik, K.sport]
        let leistungsfaecher = Array(lfPool.shuffled(using: &rng).prefix(3))
        for key in leistungsfaecher { add(key, L.leistungsfach) }
        for key in [K.deutsch, K.mathematik, K.geschichte, K.englisch] { add(key, L.basisfach) }

        // R-08 patterns.
        let geoLF = leistungsfaecher.contains(K.geographie)
        let gkLF = leistungsfaecher.contains(K.gemeinschaftskunde)
        if geoLF {
            add(K.gemeinschaftskunde, L.basisfach, pick([[1, 2], [1], [1, 4]]))
        } else if gkLF {
            add(K.geographie, L.basisfach, [2, 3])
        } else if leistungsfaecher.contains(K.wirtschaft) {
            add(K.gemeinschaftskunde, L.basisfach, pick([[1], [1, 4], [1, 2]]))
            add(K.geographie, L.basisfach, pick([[2, 3], [3]]))
        } else {
            add(K.gemeinschaftskunde, L.basisfach, [1, 4])
            add(K.geographie, L.basisfach, [2, 3])
        }

        if chance(0.7) { add(K.physik, L.basisfach) }
        if chance(0.5) { add(K.biologie, L.basisfach) }
        if chance(0.3) { add(K.chemie, L.basisfach) }
        if chance(0.3) { add(pick([K.nwt, K.informatik]), L.basisfach) }
        if chance(0.3) { add(K.franzoesisch, L.basisfach) }
        if chance(0.15) { add(K.spanischSpaet, L.wahlbereich) }   // never one of the two languages (V-15)

        if !leistungsfaecher.contains(K.musik) && !leistungsfaecher.contains(K.bildendeKunst) {
            let (first, second) = chance(0.5) ? (K.musik, K.bildendeKunst) : (K.bildendeKunst, K.musik)
            if chance(0.95) {
                let count = Int.random(in: 1...4, using: &rng)
                add(first, L.basisfach, Array([1, 2, 3, 4].shuffled(using: &rng).prefix(count)).sorted())
            }
            if chance(0.2) { add(second, L.basisfach, [1, 2]) }
        }
        if chance(0.6) { add(K.religionEv, L.basisfach, removable: true) }
        if chance(0.4) { add(K.ethik, L.basisfach, removable: true) }
        if chance(0.6) { add(K.sport, L.basisfach, removable: true) }
        if chance(0.3) { add(K.literaturTheater, L.wahlbereich, [1, 2], removable: true) }
        if chance(0.2) { add(K.darstellendeGeometrie, L.wahlbereich, [3, 4], removable: true) }

        let hasBLL = chance(0.3)
        let target = hasBLL ? Int.random(in: 40...41, using: &rng) : Int.random(in: 40...43, using: &rng)
        var count = f.plan.courses.count
        while count > target {
            let candidates = removable.filter { key in f.subjects.contains { $0.catalogKey == key } }
            guard !candidates.isEmpty else { return nil }
            let key = pick(candidates)
            guard let index = f.subjects.firstIndex(where: { $0.catalogKey == key }),
                let halfYear = f.subjects[index].halfYears.randomElement(using: &rng)
            else { return nil }
            f.subjects[index].levels[halfYear] = nil
            f.coursePoints[AbiturBWCourse(f.subjects[index].id, halfYear: halfYear)] = nil
            if f.subjects[index].levels.isEmpty { f.subjects.remove(at: index) }
            count -= 1
        }
        for key in [K.philosophie, K.psychologie, K.astronomie, K.geologie, K.vkMathematik] where count < target {
            let halfYears = Array([1, 2, 3, 4].prefix(min(2, target - count)))
            add(key, L.wahlbereich, halfYears)
            count += halfYears.count
        }
        guard count == target else { return nil }

        // Exam subjects and results.
        let eligible = f.plan.subjects.filter(AbiturBWRules.isEligibleOralSubject).shuffled(using: &rng)
        f.oralSubjects = Array(eligible.prefix(chance(0.85) ? 2 : 1)).map(\.id)
        for subject in f.plan.subjects {
            let role: AbiturBWExamRole
            if subject.isLeistungsfach { role = .written }
            else if f.oralSubjects.contains(subject.id) { role = .oral }
            else { continue }
            var parts: [String: Int] = [:]
            for kind in AbiturBWBlockII.requiredParts(of: subject, as: role) { parts[kind] = points() }
            if chance(role == .written ? 0.3 : 0.1) { parts[AbiturBWKeys.Kind.oralAdditional] = points() }
            f.exams[subject.id] = AbiturBWExamParts(points: parts)
        }
        if hasBLL {
            let placement: BesondereLernleistung.Placement =
                pick([.automatic, .automatic, .automatic, .notCounted, .blockI, .blockII])
            f.bll = BesondereLernleistung(courseResults: [points(), points()], documentation: points(),
                                          colloquium: points(), placement: placement)
        }
        return f
    }
}

// MARK: - Exhaustive search

/// Tries every set of counted courses for every BLL placement and keeps the best by
/// (passes every check, E_I + E_II).
struct ExhaustiveSearch {
    typealias Rules = AbiturBWRules
    typealias Tag = AbiturBWKeys.Tag
    typealias K = AbiturBWKeys.Subject
    typealias L = AbiturBWKeys.Level

    struct Rank: Equatable, CustomStringConvertible {
        var passes: Bool
        var total: Int

        init(passes: Bool, total: Int) {
            self.passes = passes
            self.total = total
        }

        init(_ outcome: AbiturBWOutcome) {
            passes = outcome.blockI.passed && (outcome.blockII?.passed ?? true)
            total = outcome.blockI.result + (outcome.blockII?.result ?? 0)
        }

        func beats(_ other: Rank) -> Bool { (passes ? 1 : 0, total) > (other.passes ? 1 : 0, other.total) }

        var description: String { "\(passes ? "pass" : "fail") \(total)" }
    }

    enum Placement: Equatable {
        case none, notCounted, blockI
        case blockII(SubjectID?)
    }

    let plan: AbiturBWPlan
    let points: [Int]
    let index: [AbiturBWCourse: Int]
    let leistungsfaecher: [AbiturBWPlan.Subject]
    let orals: [AbiturBWPlan.Subject]
    let bllNote: Int?
    let written: [AbiturBWExamSubjectResult]
    let oral: [AbiturBWExamSubjectResult]

    // R-06 and R-08 as masks.
    let forced: UInt64
    let geoOneOf: UInt64
    let languages: [UInt64]
    let sciences: [UInt64]
    let pairLanguages: [UInt64]
    let secondSciences: [UInt64]
    let kunstMusik: [UInt64]
    let composable: Bool

    init(_ fixture: AbiturBWFixture) throws {
        plan = fixture.plan
        let courses = plan.courses
        index = Dictionary(uniqueKeysWithValues: courses.enumerated().map { ($0.element, $0.offset) })
        points = courses.map { fixture.coursePoints[$0] ?? 0 }
        leistungsfaecher = plan.leistungsfaecher
        orals = plan.uniqueOralSubjects.compactMap(plan.subject)
        bllNote = plan.besondereLernleistung.flatMap(Rules.bllGesamtnote)
        written = try leistungsfaecher.map {
            AbiturBWExamSubjectResult(subjectID: $0.id, role: .written, points: try AbiturBWBlockII.result(
                of: $0, as: .written, parts: fixture.exams[$0.id]))
        }
        oral = try orals.map {
            AbiturBWExamSubjectResult(subjectID: $0.id, role: .oral, points: try AbiturBWBlockII.result(
                of: $0, as: .oral, parts: fixture.exams[$0.id]))
        }

        let index = index
        func mask(_ courses: [AbiturBWCourse]) -> UInt64 {
            courses.reduce(0) { $0 | (1 << UInt64(index[$1] ?? 0)) }
        }
        let subjects = plan.subjects
        func full(_ subjects: [AbiturBWPlan.Subject]) -> [UInt64] {
            subjects.filter { $0.courses.count == 4 }.map { mask($0.courses) }
        }
        func fullSubject(_ tag: String) -> UInt64? {
            subjects.first { $0.has(tag) && $0.courses.count == 4 }.map { mask($0.courses) }
        }
        let deutsch = fullSubject(Tag.deutsch), mathematik = fullSubject(Tag.mathematik)
        let geschichte = fullSubject(Tag.geschichte)
        composable = deutsch != nil && mathematik != nil && geschichte != nil

        // R-08 / V-09, read independently of AbiturBWRules.geoGKRequirement.
        let geo = subjects.first { $0.catalogKey == K.geographie }
        let gk = subjects.first { $0.catalogKey == K.gemeinschaftskunde }
        let geoBasis = mask(geo?.courses(at: L.basisfach) ?? [])
        let gkBasisCourses = gk?.courses(at: L.basisfach) ?? []
        var geoRequired: UInt64 = 0, oneOf: UInt64 = 0
        if geo?.isLeistungsfach == true || gk?.isLeistungsfach == true {
            geoRequired = geoBasis | mask(gkBasisCourses)
        } else if leistungsfaecher.contains(where: { $0.catalogKey == K.wirtschaft }) {
            geoRequired = mask(Array(gkBasisCourses.prefix(1)))
            oneOf = geoBasis
        } else {
            geoRequired = geoBasis | mask(gkBasisCourses)
        }
        geoOneOf = oneOf
        forced = mask(leistungsfaecher.flatMap(\.courses)) | (deutsch ?? 0) | (mathematik ?? 0)
            | (geschichte ?? 0) | geoRequired
        languages = full(subjects.filter { $0.has(Tag.fremdsprache) })
        sciences = full(subjects.filter { $0.has(Tag.naturwissenschaft) })
        pairLanguages = full(subjects.filter { $0.has(Tag.fremdsprache) })   // V-15 default: not late ones
        secondSciences = full(subjects.filter { $0.has(Tag.nwtInformatik) })
        kunstMusik = subjects.filter { $0.has(Tag.kunstMusik) }.map { mask($0.courses) }
    }

    func mask(_ courses: [AbiturBWCourse]) -> UInt64 {
        courses.reduce(0) { $0 | (1 << UInt64(index[$1] ?? 0)) }
    }

    /// R-06 as a predicate on the counted set.
    func isLegal(_ counted: UInt64, oralMask: UInt64) -> Bool {
        func has(_ m: UInt64) -> Bool { counted & m == m }
        guard composable, has(forced | oralMask) else { return false }
        if geoOneOf != 0 && counted & geoOneOf == 0 { return false }
        guard languages.contains(where: has), sciences.contains(where: has) else { return false }
        let twoLanguages = pairLanguages.filter(has).count >= 2
        let twoSciences = sciences.filter(has).count >= 2
        let scienceAndSecond = sciences.contains(where: has) && secondSciences.contains(where: has)
        guard twoLanguages || twoSciences || scienceAndSecond else { return false }
        return kunstMusik.contains { (counted & $0).nonzeroBitCount >= 2 }
    }

    func placements() -> [Placement]? {
        guard let bll = plan.besondereLernleistung else { return [.none] }
        let examSubjects = leistungsfaecher + orals
        let replacing: [Placement] = orals.count == 2
            ? orals.filter { Rules.canBLLReplace($0, among: examSubjects) }.map { .blockII($0.id) }
            : [.blockII(nil)]
        switch bll.placement {
        case .notCounted: return [.notCounted]
        case .blockI: return [.blockI]
        case .blockII: return replacing.isEmpty ? nil : replacing
        case .automatic: return [.notCounted, .blockI] + (orals.count == 2 ? replacing : [])
        }
    }

    func examOrals(_ placement: Placement) -> [AbiturBWPlan.Subject] {
        guard case .blockII(let replaced) = placement else { return orals }
        return orals.filter { $0.id != replaced }
    }

    func best() -> Rank? {
        guard let placements = placements() else { return nil }
        let n = points.count
        let lfSums = leistungsfaecher.map { $0.courses.map { points[index[$0] ?? 0] }.reduce(0, +) }
        let bestDouble = [lfSums[0] + lfSums[1], lfSums[0] + lfSums[2], lfSums[1] + lfSums[2]].max() ?? 0
        let totalAll = points.reduce(0, +)
        let underAll = points.filter { $0 < 5 }.count
        let zeroAll = points.filter { $0 == 0 }.count
        let underLF = leistungsfaecher.flatMap(\.courses).filter { points[index[$0] ?? 0] < 5 }.count
        let zeroCompulsory = plan.subjects.filter { $0.has(Tag.pflicht) }.flatMap(\.courses)
            .filter { points[index[$0] ?? 0] == 0 }.count
        let all: UInt64 = (1 << UInt64(n)) - 1

        var best: Rank?
        for placement in placements {
            let includesBLL = placement == .blockI
            let slots = 40 - (includesBLL ? 2 : 0)
            let excludedCount = n - slots
            guard excludedCount >= 0 else { continue }
            let examOrals = examOrals(placement)
            let oralMask = mask(examOrals.flatMap(\.courses))
            var examSubjects = written + oral.filter { result in examOrals.contains { $0.id == result.subjectID } }
            if case .blockII = placement, let bllNote {
                examSubjects.append(AbiturBWExamSubjectResult(subjectID: nil, role: .besondereLernleistung,
                                                              points: 4 * bllNote))
            }
            let blockII = examSubjects.count == 5 ? AbiturBWBlockII.evaluate(examSubjects) : nil
            let bll = includesBLL ? (bllNote ?? 0) : 0

            forEachExclusion(excludedCount, from: 0, n: n) { excluded, sum, under, zeros in
                guard isLegal(all & ~excluded, oralMask: oralMask) else { return }
                let weighted = totalAll - sum + bestDouble + 2 * bll
                let underpoint = underAll - under + (includesBLL && bll < 5 ? 2 : 0)
                let zeroCounted = zeroAll - zeros + (includesBLL && bll == 0 ? 2 : 0)
                let resultI = Rules.blockIResult(weightedPoints: weighted)
                let passesI = resultI >= 200 && underpoint <= 8 && underLF <= 3 && zeroCounted == 0
                    && zeroCompulsory == 0
                let rank = Rank(passes: passesI && (blockII?.passed ?? true),
                                total: resultI + (blockII?.result ?? 0))
                if best.map(rank.beats) ?? true { best = rank }
            }
        }
        return best
    }

    private func forEachExclusion(
        _ count: Int, from start: Int, n: Int, mask: UInt64 = 0, sum: Int = 0, under: Int = 0, zeros: Int = 0,
        _ body: (UInt64, Int, Int, Int) -> Void
    ) {
        guard count > 0 else {
            body(mask, sum, under, zeros)
            return
        }
        guard start <= n - count else { return }
        for i in start...(n - count) {
            let p = points[i]
            forEachExclusion(count - 1, from: i + 1, n: n, mask: mask | (1 << UInt64(i)), sum: sum + p,
                             under: under + (p < 5 ? 1 : 0), zeros: zeros + (p == 0 ? 1 : 0), body)
        }
    }

    // MARK: Checking the optimizer's choice

    func isLegal(_ outcome: AbiturBWOutcome) -> Bool {
        let placement: Placement
        switch outcome.bllPlacement {
        case .none: placement = .none
        case .notCounted: placement = .notCounted
        case .blockI: placement = .blockI
        case .blockII(let replaced): placement = .blockII(replaced)
        }
        let slots = 40 - (outcome.selection.includesBLL ? 2 : 0)
        let leistungsfachIDs = Set(leistungsfaecher.map(\.id))
        return outcome.selection.counted.count == slots
            && outcome.selection.includesBLL == (placement == .blockI)
            && outcome.selection.doubled.count == 2 && outcome.selection.doubled.isSubset(of: leistungsfachIDs)
            && isLegal(mask(Array(outcome.selection.counted.keys)),
                       oralMask: mask(examOrals(placement).flatMap(\.courses)))
    }

    func weightedPoints(of outcome: AbiturBWOutcome) -> Int {
        let counted = outcome.selection.counted.keys.map { points[index[$0] ?? 0] }.reduce(0, +)
        let doubled = plan.subjects.filter { outcome.selection.doubled.contains($0.id) }.flatMap(\.courses)
            .map { points[index[$0] ?? 0] }.reduce(0, +)
        return counted + doubled + (outcome.selection.includesBLL ? 2 * (bllNote ?? 0) : 0)
    }
}
