import Foundation

/// The Abitur BW rules of rule set "abitur-2028" (PLAN §6).
///
/// Every [Verify] item (PLAN §6.4) is one named constant or function here, with a doc comment
/// naming its V-ID, so confirming or correcting one is a single change plus its test.
/// The calculation rules (R-02…R-22) follow the catalog, in the order of PLAN §6.
///
/// Sources: LF28 = Leitfaden Abitur 2028 (KM BW, 16.12.2025), AGVO18 = AGVO as published in
/// GBl. 2018 Nr. 17 (PLAN §6.1).
public enum AbiturBWRules {
    /// R-01: official grades are whole points 0–15 (LF28 p.8, AGVO18 §6).
    public static let pointsRange = 0...15

    /// **V-12** (PLAN §6.4): the rule set is labelled "abitur-2028". Later cohorts (including
    /// G9) need a check against their own Leitfaden before they are enabled.
    public static let rulesetVersion = "abitur-2028"

    /// **V-12** (PLAN §6.4): the Abitur years this rule set is enabled for. Default: 2028 only.
    public static let supportedCohorts = 2028...2028

    /// **V-13** (PLAN §6.4): the subject catalog with its tags: which subjects exist, their
    /// Aufgabenfeld (`af1`/`af2`/`af3`/`none`), Pflicht- or Wahlbereich, and late-starting
    /// languages as separate entries without the `fremdsprache` tag. Default: the table
    /// confirmed by the owner on 2026-12-16, pending a check against LF28/AGVO.
    ///
    /// Also carries two other [Verify] defaults:
    /// - **V-07**: only DG, Astronomie, Geologie, Philosophie, Psychologie have `max2courses`;
    ///   no subject carries a Block I counting limit (Sport, Ethik/Religion, Wahlbereich).
    /// - **V-10**: NwT and Informatik have `nwt-informatik`, so either may be the second
    ///   science next to a natural science (LF28 p.13).
    public static let subjectCatalog: [SubjectTemplate] = {
        typealias S = AbiturBWKeys.Subject
        typealias T = AbiturBWKeys.Tag
        func entry(
            _ key: String, _ name: LocalizedStringResource, short: LocalizedStringResource? = nil,
            _ tags: String...
        ) -> SubjectTemplate {
            SubjectTemplate(key: key, name: name, shortName: short, tags: Set(tags))
        }
        return [
            // Aufgabenfeld I: sprachlich-literarisch-künstlerisch
            entry(S.deutsch, LocalizedStringResource("abiturbw.subject.deutsch", defaultValue: "German"),
                  T.aufgabenfeld1, T.pflicht, T.deutsch),
            entry(S.englisch, LocalizedStringResource("abiturbw.subject.englisch", defaultValue: "English"),
                  T.aufgabenfeld1, T.pflicht, T.fremdsprache),
            entry(S.franzoesisch, LocalizedStringResource("abiturbw.subject.franzoesisch", defaultValue: "French"),
                  T.aufgabenfeld1, T.pflicht, T.fremdsprache),
            entry(S.latein, LocalizedStringResource("abiturbw.subject.latein", defaultValue: "Latin"),
                  T.aufgabenfeld1, T.pflicht, T.fremdsprache),
            entry(S.griechisch, LocalizedStringResource("abiturbw.subject.griechisch", defaultValue: "Ancient Greek"),
                  T.aufgabenfeld1, T.pflicht, T.fremdsprache),
            entry(S.spanisch, LocalizedStringResource("abiturbw.subject.spanisch", defaultValue: "Spanish"),
                  T.aufgabenfeld1, T.pflicht, T.fremdsprache),
            entry(S.italienisch, LocalizedStringResource("abiturbw.subject.italienisch", defaultValue: "Italian"),
                  T.aufgabenfeld1, T.pflicht, T.fremdsprache),
            entry(S.russisch, LocalizedStringResource("abiturbw.subject.russisch", defaultValue: "Russian"),
                  T.aufgabenfeld1, T.pflicht, T.fremdsprache),
            entry(S.spanischSpaet, LocalizedStringResource(
                "abiturbw.subject.spanisch.spaet", defaultValue: "Spanish (late start)"),
                  T.aufgabenfeld1, T.wahl, T.fremdspracheSpaet),
            entry(S.italienischSpaet, LocalizedStringResource(
                "abiturbw.subject.italienisch.spaet", defaultValue: "Italian (late start)"),
                  T.aufgabenfeld1, T.wahl, T.fremdspracheSpaet),
            entry(S.russischSpaet, LocalizedStringResource(
                "abiturbw.subject.russisch.spaet", defaultValue: "Russian (late start)"),
                  T.aufgabenfeld1, T.wahl, T.fremdspracheSpaet),
            entry(S.bildendeKunst, LocalizedStringResource("abiturbw.subject.bildende-kunst", defaultValue: "Art"),
                  T.aufgabenfeld1, T.pflicht, T.kunstMusik),
            entry(S.musik, LocalizedStringResource("abiturbw.subject.musik", defaultValue: "Music"),
                  T.aufgabenfeld1, T.pflicht, T.kunstMusik),
            entry(S.vkSprache, LocalizedStringResource(
                "abiturbw.subject.vk-sprache", defaultValue: "In-depth course: Language"),
                  short: LocalizedStringResource("abiturbw.subject.vk-sprache.short", defaultValue: "VK Language"),
                  T.aufgabenfeld1, T.wahl),
            entry(S.literaturTheater, LocalizedStringResource(
                "abiturbw.subject.literatur-theater", defaultValue: "Literature and Theatre"),
                  short: LocalizedStringResource("abiturbw.subject.literatur-theater.short", defaultValue: "LuT"),
                  T.aufgabenfeld1, T.wahl, T.lut),

            // Aufgabenfeld II: gesellschaftswissenschaftlich
            entry(S.geschichte, LocalizedStringResource("abiturbw.subject.geschichte", defaultValue: "History"),
                  T.aufgabenfeld2, T.pflicht, T.geschichte),
            entry(S.geographie, LocalizedStringResource("abiturbw.subject.geographie", defaultValue: "Geography"),
                  short: LocalizedStringResource("abiturbw.subject.geographie.short", defaultValue: "Geo"),
                  T.aufgabenfeld2, T.pflicht, T.geoGK),
            entry(S.gemeinschaftskunde, LocalizedStringResource(
                "abiturbw.subject.gemeinschaftskunde", defaultValue: "Civics"),
                  short: LocalizedStringResource("abiturbw.subject.gemeinschaftskunde.short", defaultValue: "Civics"),
                  T.aufgabenfeld2, T.pflicht, T.geoGK),
            entry(S.wirtschaft, LocalizedStringResource("abiturbw.subject.wirtschaft", defaultValue: "Economics"),
                  T.aufgabenfeld2, T.pflicht, T.wirtschaft),
            entry(S.religionEv, LocalizedStringResource(
                "abiturbw.subject.religion.ev", defaultValue: "Religious Education (Protestant)"),
                  short: LocalizedStringResource("abiturbw.subject.religion.ev.short", defaultValue: "RE (Prot.)"),
                  T.aufgabenfeld2, T.pflicht),
            entry(S.religionKath, LocalizedStringResource(
                "abiturbw.subject.religion.kath", defaultValue: "Religious Education (Catholic)"),
                  short: LocalizedStringResource("abiturbw.subject.religion.kath.short", defaultValue: "RE (Cath.)"),
                  T.aufgabenfeld2, T.pflicht),
            entry(S.ethik, LocalizedStringResource("abiturbw.subject.ethik", defaultValue: "Ethics"),
                  T.aufgabenfeld2, T.pflicht),
            entry(S.philosophie, LocalizedStringResource("abiturbw.subject.philosophie", defaultValue: "Philosophy"),
                  T.aufgabenfeld2, T.wahl, T.max2Courses),
            entry(S.psychologie, LocalizedStringResource("abiturbw.subject.psychologie", defaultValue: "Psychology"),
                  T.aufgabenfeld2, T.wahl, T.max2Courses),

            // Aufgabenfeld III: mathematisch-naturwissenschaftlich-technisch
            entry(S.mathematik, LocalizedStringResource("abiturbw.subject.mathematik", defaultValue: "Mathematics"),
                  short: LocalizedStringResource("abiturbw.subject.mathematik.short", defaultValue: "Maths"),
                  T.aufgabenfeld3, T.pflicht, T.mathematik),
            entry(S.physik, LocalizedStringResource("abiturbw.subject.physik", defaultValue: "Physics"),
                  T.aufgabenfeld3, T.pflicht, T.naturwissenschaft),
            entry(S.chemie, LocalizedStringResource("abiturbw.subject.chemie", defaultValue: "Chemistry"),
                  T.aufgabenfeld3, T.pflicht, T.naturwissenschaft),
            entry(S.biologie, LocalizedStringResource("abiturbw.subject.biologie", defaultValue: "Biology"),
                  short: LocalizedStringResource("abiturbw.subject.biologie.short", defaultValue: "Bio"),
                  T.aufgabenfeld3, T.pflicht, T.naturwissenschaft),
            entry(S.nwt, LocalizedStringResource("abiturbw.subject.nwt", defaultValue: "Science and Technology"),
                  short: LocalizedStringResource("abiturbw.subject.nwt.short", defaultValue: "NwT"),
                  T.aufgabenfeld3, T.pflicht, T.nwtInformatik),
            entry(S.informatik, LocalizedStringResource(
                "abiturbw.subject.informatik", defaultValue: "Computer Science"),
                  short: LocalizedStringResource("abiturbw.subject.informatik.short", defaultValue: "CS"),
                  T.aufgabenfeld3, T.pflicht, T.nwtInformatik),
            entry(S.vkMathematik, LocalizedStringResource(
                "abiturbw.subject.vk-mathematik", defaultValue: "In-depth course: Mathematics"),
                  short: LocalizedStringResource("abiturbw.subject.vk-mathematik.short", defaultValue: "VK Maths"),
                  T.aufgabenfeld3, T.wahl),
            entry(S.darstellendeGeometrie, LocalizedStringResource(
                "abiturbw.subject.darstellende-geometrie", defaultValue: "Descriptive Geometry"),
                  short: LocalizedStringResource("abiturbw.subject.darstellende-geometrie.short", defaultValue: "DG"),
                  T.aufgabenfeld3, T.wahl, T.max2Courses),
            entry(S.astronomie, LocalizedStringResource("abiturbw.subject.astronomie", defaultValue: "Astronomy"),
                  T.aufgabenfeld3, T.wahl, T.max2Courses),
            entry(S.geologie, LocalizedStringResource("abiturbw.subject.geologie", defaultValue: "Geology"),
                  T.aufgabenfeld3, T.wahl, T.max2Courses),

            // No Aufgabenfeld
            entry(S.sport, LocalizedStringResource("abiturbw.subject.sport", defaultValue: "Physical Education"),
                  short: LocalizedStringResource("abiturbw.subject.sport.short", defaultValue: "PE"),
                  T.noAufgabenfeld, T.pflicht, T.sport),
            entry(S.seminarkurs, LocalizedStringResource("abiturbw.subject.seminarkurs", defaultValue: "Seminar course"),
                  T.noAufgabenfeld, T.wahl),
        ]
    }()
}

private typealias Level = AbiturBWKeys.Level
private typealias Tag = AbiturBWKeys.Tag
private typealias Key = AbiturBWKeys.Subject

// MARK: - Kursstufe (R-02…R-05)

extension AbiturBWRules {
    /// R-02: a course **below** this many points is "unterpunktet" (LF28 p.8).
    public static let underpointBelow = 5

    /// R-03: the Kursstufe has four half-years; a course is one subject in one of them
    /// (LF28 p.5, p.48).
    public static let halfYears = 1...4

    /// R-04: three Leistungsfächer, four courses each (LF28 p.7).
    public static let leistungsfachCount = 3

    /// R-04: at least this many Leistungsfächer must be core subjects (`isCoreLeistungsfach`).
    /// A setup warning only.
    public static let coreLeistungsfachMinimum = 2

    /// R-04: Deutsch, Mathematik, a foreign language begun by Klasse 8, or a natural science
    /// (LF28 p.7).
    public static func isCoreLeistungsfach(_ subject: AbiturBWPlan.Subject) -> Bool {
        subject.has(Tag.deutsch) || subject.has(Tag.mathematik) || subject.has(Tag.fremdsprache)
            || subject.has(Tag.naturwissenschaft)
    }

    // R-05 (minimum number of Klausuren per half-year, LF28 p.8) is informational only and not
    // modelled.
}

// MARK: - Block I (R-06…R-12)

extension AbiturBWRules {
    /// R-06: exactly 40 courses count in Block I (LF28 p.12–13, AGVO18 §17(1)).
    public static let countedCourseCount = 40

    /// R-06: "4 courses" of a subject means all four half-years.
    public static let fullSubjectCourseCount = 4

    /// R-06.2, R-07: two courses of **one** of Bildende Kunst or Musik, any two of that subject
    /// (AGVO18 §17(1) 2e).
    public static let kunstMusikCourseCount = 2

    /// **V-15** (PLAN §6.4): whether a late-starting foreign language (`fremdsprache-spaet`) can
    /// be one of the two foreign languages of R-06.4. §6 doesn't say. Default (owner,
    /// 2026-12-16): no, only languages begun by Klasse 8 at the latest (`fremdsprache`).
    public static let lateForeignLanguagesCountForTwoLanguages = false

    /// R-06.4 with V-15: a foreign language that can be one of the two foreign languages.
    public static func countsAsForeignLanguageForPair(_ subject: AbiturBWPlan.Subject) -> Bool {
        subject.has(Tag.fremdsprache)
            || (lateForeignLanguagesCountForTwoLanguages && subject.has(Tag.fremdspracheSpaet))
    }

    /// R-06.4 with **V-10** (PLAN §6.4): NwT or Informatik may be the second science next to a
    /// natural science (LF28 p.13 footnote; not in AGVO18). Default: allowed (the catalog gives
    /// both the `nwt-informatik` tag).
    public static func countsAsSecondScience(_ subject: AbiturBWPlan.Subject) -> Bool {
        subject.has(Tag.nwtInformatik)
    }

    /// The Geographie and Gemeinschaftskunde courses Block I must contain (R-06.2, R-08).
    public struct GeoGKRequirement: Sendable, Equatable {
        /// All of these count.
        public var compulsory: [AbiturBWCourse]
        /// At least one of these counts as well; empty if there's nothing to choose.
        public var oneOf: [AbiturBWCourse]
    }

    /// R-08 with **V-09** (PLAN §6.4). The half-years come from the user's enrollments; only
    /// Basisfach courses are looked at (Leistungsfach courses always count).
    /// - Normally all Geographie and Gemeinschaftskunde courses are compulsory (AGVO18 §10(4)).
    /// - **V-09**: if Geographie or Gemeinschaftskunde is a Leistungsfach, all Basisfach courses
    ///   of the other subject are compulsory. Default until the Oberstufenberater confirms it.
    ///   This takes precedence over the Wirtschaft rule below.
    /// - With Leistungsfach Wirtschaft only the first Gemeinschaftskunde course and one
    ///   Geographie course are compulsory (LF28 p.7, p.16).
    public static func geoGKRequirement(_ plan: AbiturBWPlan) -> GeoGKRequirement {
        let geo = plan.subjects.first { $0.catalogKey == Key.geographie }
        let gk = plan.subjects.first { $0.catalogKey == Key.gemeinschaftskunde }
        let geoBasis = geo?.courses(at: Level.basisfach) ?? []
        let gkBasis = gk?.courses(at: Level.basisfach) ?? []
        if geo?.isLeistungsfach == true || gk?.isLeistungsfach == true {
            return GeoGKRequirement(compulsory: geoBasis + gkBasis, oneOf: [])
        }
        if plan.leistungsfaecher.contains(where: { $0.has(Tag.wirtschaft) }) {
            return GeoGKRequirement(compulsory: Array(gkBasis.prefix(1)), oneOf: geoBasis)
        }
        return GeoGKRequirement(compulsory: geoBasis + gkBasis, oneOf: [])
    }

    /// R-09: two of the three Leistungsfächer count twice (LF28 p.12).
    public static let doubledLeistungsfachCount = 2

    /// R-09, R-10: S, the number of weighted course results: 40 courses plus the 8 courses of
    /// the two doubled Leistungsfächer once more.
    public static let blockIWeightedCourseCount = 48

    /// R-10: the maximum of Block I (S × 15 × 40 / 48).
    public static let blockIMaximum = 600

    /// R-10 with **V-01** (PLAN §6.4): E_I = P / S × 40, rounded to whole points "in üblicher
    /// Weise" (AGVO18 Anlage 1; LF28 p.12). An exact .5 happens when P ≡ 3 (mod 6).
    /// Default: round half up.
    public static func blockIResult(weightedPoints: Int) -> Int {
        roundOfficial(fraction(countedCourseCount * weightedPoints, blockIWeightedCourseCount))
    }

    /// R-11: a Besondere Lernleistung in Block I counts as two courses, its Gesamtnote twice
    /// (max 30 points; LF28 p.13, AGVO18 §17(1)).
    public static let bllCourseCount = 2

    /// R-11 with **V-11** (PLAN §6.4): Gesamtnote = ½ the two half-year courses + ¼ Kolloquium
    /// + ¼ Dokumentation (LF28 p.16, AGVO18 §15(3)), i.e. (c1 + c2 + K + D) / 4.
    /// Default rounding: half up to whole points. `nil` until every part is entered and valid.
    public static func bllGesamtnote(_ bll: BesondereLernleistung) -> Int? {
        guard bll.courseResults.count == 2, let documentation = bll.documentation,
            let colloquium = bll.colloquium
        else { return nil }
        let parts = bll.courseResults + [documentation, colloquium]
        guard parts.allSatisfy(pointsRange.contains) else { return nil }
        return roundOfficial(fraction(parts.reduce(0, +), 4))
    }

    /// R-12: E_I must reach 200 (LF28 p.20, AGVO18 §28(1)).
    public static let blockIMinimum = 200

    /// R-12: at most 8 counted courses below 5 points, in single weighting: a doubled course
    /// counts once (AGVO18 §17(1) "in einfacher Wertung").
    public static let maxUnderpointCourses = 8

    /// R-12: of those, at most 3 in Leistungsfächern.
    public static let maxUnderpointLeistungsfachCourses = 3

    /// **V-14** (PLAN §6.4): a BLL counted in Block I counts as this many courses in the R-12
    /// checks: a Gesamtnote below 5 is that many courses below 5, a Gesamtnote of 0 that many
    /// 0-point courses. §6 doesn't say. Default (owner, 2026-12-16): two, as R-11 says it counts
    /// as two courses.
    public static let bllCountsAsUnderpointCourses = 2

    /// **V-06** (PLAN §6.4): a 0-point course fails Block I if it is **counted** (AGVO18 §17(1)).
    /// Default: checked; together with `zeroFailsWhenCompulsory`, either fails.
    public static let zeroFailsWhenCounted = true

    /// **V-06** (PLAN §6.4): a 0-point course fails Block I if it is **compulsory**
    /// (belegpflichtig), counted or not (LF28 p.20). Default: checked.
    public static let zeroFailsWhenCompulsory = true

    /// **V-16** (PLAN §6.4): which courses count as compulsory (belegpflichtig) for V-06; Steady
    /// doesn't know the exact Belegpflicht. Default (owner, 2026-12-16): every course of a
    /// Pflichtbereich subject (catalog tag `pflicht`), at any level. Errs towards a warning.
    public static func isCompulsoryForZeroCheck(_ subject: AbiturBWPlan.Subject) -> Bool {
        subject.has(Tag.pflicht)
    }
}

// MARK: - Block II (R-13…R-19)

extension AbiturBWRules {
    /// R-13: two oral exam subjects next to the three written Leistungsfächer (LF28 p.9).
    public static let oralExamSubjectCount = 2

    /// R-13: five exam subjects.
    public static let examSubjectCount = 5

    /// R-13: the exam subjects must cover all three Aufgabenfelder (AGVO18 §21(2)).
    public static let requiredAufgabenfelder = [Tag.aufgabenfeld1, Tag.aufgabenfeld2, Tag.aufgabenfeld3]

    /// R-13: Deutsch and Mathematik must both be exam subjects.
    public static let compulsoryExamSubjectTags = [Tag.deutsch, Tag.mathematik]

    /// R-13: Wahlbereich subjects that may be oral exam subjects: VK Mathematik, VK Sprache,
    /// Informatik, Literatur und Theater (plus late-starting foreign languages, by tag).
    public static let oralEligibleWahlSubjects: Set<String> = [
        Key.vkMathematik, Key.vkSprache, Key.informatik, Key.literaturTheater,
    ]

    /// R-13: Geographie or Gemeinschaftskunde as oral subject only with all four half-years.
    public static let geoGKOralHalfYears = 4

    /// R-13 (LF28 p.9, AGVO18 §21(2)): an oral exam subject is a Basisfach of the
    /// Pflichtbereich, one of `oralEligibleWahlSubjects`, or a late-starting foreign language.
    /// Never a Leistungsfach.
    public static func isEligibleOralSubject(_ subject: AbiturBWPlan.Subject) -> Bool {
        guard !subject.isLeistungsfach else { return false }
        if subject.has(Tag.pflicht) && subject.levels.values.contains(Level.basisfach) { return true }
        if let key = subject.catalogKey, oralEligibleWahlSubjects.contains(key) { return true }
        return subject.has(Tag.fremdspracheSpaet)
    }

    /// R-14: every exam subject counts four times (LF28 p.13–14, AGVO18 §17(2)).
    public static let examSubjectWeight = 4

    /// R-14: a written exam subject: 4 × s; with an additional oral exam m,
    /// 4 × (2s + m) / 3, where (2s + m) / 3 is **not** rounded and only the ×4 result is rounded
    /// half up (LF28 p.14; AGVO18 Anlage 2). `s` may be a combined result (R-15, R-16).
    public static func writtenExamSubjectResult(written s: Rational, additionalOral m: Int?) -> Int {
        let weight = Rational(examSubjectWeight)
        guard let m else { return roundOfficial(weight * s) }
        return roundOfficial(weight * (Rational(2) * s + Rational(m)) / Rational(3))
    }

    /// R-14: an oral exam subject: 4 × m, rounded half up. `m` may be combined (R-17, V-17).
    public static func oralExamSubjectResult(oral m: Rational) -> Int {
        roundOfficial(Rational(examSubjectWeight) * m)
    }

    /// R-15: modern foreign languages, whose written exam has a Kommunikationsprüfung
    /// (LF28 p.9). Latein and Griechisch have none.
    public static let modernForeignLanguages: Set<String> = [
        Key.englisch, Key.franzoesisch, Key.spanisch, Key.italienisch, Key.russisch,
    ]

    /// R-15 with **V-02** (PLAN §6.4): written part weight. LF28 says 3 : 1, AGVO18 §24(2)
    /// says 2 : 1. Default: 3 (newer source).
    public static let foreignLanguageWrittenWeight = 3

    /// R-15 with **V-02**: Kommunikationsprüfung weight. Default: 1.
    public static let kommunikationWeight = 1

    /// R-15 with **V-03** (PLAN §6.4): the written result of a modern foreign language,
    /// (3w + k) / 4. Default: **not** rounded (exact), so written-only gives exactly 3w + k.
    public static func foreignLanguageWrittenResult(written: Int, kommunikation: Int) -> Rational {
        fraction(foreignLanguageWrittenWeight * written + kommunikationWeight * kommunikation,
                 foreignLanguageWrittenWeight + kommunikationWeight)
    }

    /// R-16: Bildende Kunst, Musik and Sport as written subject have a practical part
    /// (LF28 p.9, AGVO18 §24(1)).
    public static func hasPracticalWrittenPart(_ subject: AbiturBWPlan.Subject) -> Bool {
        subject.has(Tag.kunstMusik) || subject.has(Tag.sport)
    }

    /// R-16 with **V-04** (PLAN §6.4): written and practical part weighted equally,
    /// (w + p) / 2. Default: **not** rounded, so written-only gives exactly 2(w + p).
    public static func writtenPracticalResult(written: Int, practical: Int) -> Rational {
        fraction(written + practical, 2)
    }

    /// R-17: Sport and Literatur und Theater as oral subject have a practical part
    /// (AGVO18 §26(7); not in LF28).
    public static func hasPracticalOralPart(_ subject: AbiturBWPlan.Subject) -> Bool {
        subject.has(Tag.sport) || subject.has(Tag.lut)
    }

    /// R-17 with **V-05** (PLAN §6.4): oral part weight. Default: 1 (rule in force).
    public static let oralPartWeight = 1

    /// R-17 with **V-05**: practical part weight. Default: 2.
    public static let practicalPartWeight = 2

    /// R-17 with **V-05**: (o + 2p) / 3. Default: **not** rounded before ×4.
    public static func oralPracticalResult(oral: Int, practical: Int) -> Rational {
        fraction(oralPartWeight * oral + practicalPartWeight * practical,
                 oralPartWeight + practicalPartWeight)
    }

    /// **V-17** (PLAN §6.4): an oral exam subject with an additional oral exam
    /// (Zusatzprüfung): the mean of both, (m + z) / 2, not rounded before ×4. §6 gives no
    /// formula; R-19's "0 → Zusatzprüfung with ≥ 2" implies the mean. Default (owner,
    /// 2026-12-16): the mean. A combined oral result (R-17) is averaged as a whole.
    public static func oralWithAdditionalResult(oral m: Rational, additional z: Int) -> Rational {
        (m + Rational(z)) / Rational(2)
    }

    /// R-18 (LF28 p.9, p.16; AGVO18 §17(2)): a BLL in Block II replaces one oral exam subject
    /// that is not Deutsch or Mathematik, only if the remaining exam subjects still cover all
    /// three Aufgabenfelder. The BLL itself covers none.
    public static func canBLLReplace(
        _ oral: AbiturBWPlan.Subject, among examSubjects: [AbiturBWPlan.Subject]
    ) -> Bool {
        guard !compulsoryExamSubjectTags.contains(where: oral.has) else { return false }
        let remaining = examSubjects.filter { $0.id != oral.id }
        let covered = Set(remaining.compactMap(\.aufgabenfeld))
        return requiredAufgabenfelder.allSatisfy(covered.contains)
    }

    /// **V-08** (PLAN §6.4): a BLL that replaces an oral subject is one of the five exam
    /// subjects for the ≥ 20 and ≥ 4 checks of R-19. Default: yes.
    public static let bllCountsAsExamSubject = true

    /// R-19: the maximum of Block II (5 × 4 × 15).
    public static let blockIIMaximum = 300

    /// R-19: Block II must reach 100 (LF28 p.20, AGVO18 §27(2)).
    public static let blockIIMinimum = 100

    /// R-19: at least 20 points (×4) …
    public static let strongExamSubjectPoints = 20

    /// R-19: … in three exam subjects …
    public static let strongExamSubjectCount = 3

    /// R-19: … two of them written (the Leistungsfächer).
    public static let strongWrittenExamSubjectCount = 2

    /// R-19: every exam subject at least 4 points (×4).
    public static let examSubjectMinimumPoints = 4

    // R-20: no compensation between the blocks (LF28 p.20): each block's checks stand alone.
}

// MARK: - Total (R-21, R-22)

extension AbiturBWRules {
    /// One row of the Anlage 3 table.
    public struct FinalGradeRow: Sendable, Equatable {
        /// The lowest Gesamtpunktzahl that gives this grade.
        public var minimumPoints: Int
        /// The Durchschnittsnote in tenths (25 = 2,5).
        public var gradeTenths: Int
    }

    /// R-21: the Durchschnittsnote table (LF28 p.13, AGVO18 Anlage 3), highest grade first.
    /// The source of truth; `finalGrade(totalPoints:)` only reads it. 900–823 → 1,0; then 18
    /// points per tenth down to 318–301 → 3,9; 300 → 4,0.
    public static let finalGradeTable: [FinalGradeRow] = [
        (823, 10), (805, 11), (787, 12), (769, 13), (751, 14), (733, 15), (715, 16), (697, 17),
        (679, 18), (661, 19), (643, 20), (625, 21), (607, 22), (589, 23), (571, 24), (553, 25),
        (535, 26), (517, 27), (499, 28), (481, 29), (463, 30), (445, 31), (427, 32), (409, 33),
        (391, 34), (373, 35), (355, 36), (337, 37), (319, 38), (301, 39), (300, 40),
    ].map { FinalGradeRow(minimumPoints: $0.0, gradeTenths: $0.1) }

    /// R-21: the lowest and highest Gesamtpunktzahl in the table.
    public static let totalPointsRange = 300...900

    /// R-21: the Durchschnittsnote for a Gesamtpunktzahl E_I + E_II, e.g. 570 → 5/2 (2,5).
    /// `nil` outside 300…900.
    public static func finalGrade(totalPoints: Int) -> Rational? {
        guard totalPointsRange.contains(totalPoints),
            let row = finalGradeTable.first(where: { totalPoints >= $0.minimumPoints })
        else { return nil }
        return fraction(row.gradeTenths, 10)
    }

    // R-22 (LF28 p.15), informational: the student decides the doubled Leistungsfächer, the
    // extra counted courses and the BLL placement one school day after the Hj-4 Zeugnis.
    // The optimizer's choice is a suggestion for that decision.
}

// MARK: - Rounding

extension AbiturBWRules {
    /// Every official rounding in this rule set: half up, to whole points (V-01, V-03…V-05,
    /// V-11). Official values are never negative.
    static func roundOfficial(_ value: Rational) -> Int {
        do {
            return try value.roundedHalfUp()
        } catch {
            preconditionFailure("Official values are never negative: \(value)")
        }
    }
}

/// `n / d` for the rule set's own fractions, whose denominators are positive constants.
private func fraction(_ numerator: Int, _ denominator: Int) -> Rational {
    guard let value = Rational(numerator, denominator) else {
        preconditionFailure("Invalid fraction \(numerator)/\(denominator)")
    }
    return value
}
