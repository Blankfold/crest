import Foundation
import Testing
@testable import SteadyCore

@Suite struct AbiturBWProfileTests {
    let profile = AbiturBWProfile()
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    typealias Kind = AbiturBWKeys.Kind
    typealias Tag = AbiturBWKeys.Tag
    typealias Key = AbiturBWKeys.Subject

    // MARK: Descriptor, scale, terms, levels

    @Test func descriptorNamesTheRuleSet() {
        #expect(profile.descriptor.id == "de.bw.gymnasium")
        #expect(profile.descriptor.rulesetVersion == "abitur-2028")   // V-12
        #expect(profile.descriptor.region == "DE-BW")
        #expect(AbiturBWRules.supportedCohorts == 2028...2028)        // V-12
    }

    @Test func pointsScaleIsZeroToFifteenHigherIsBetter() {   // R-01
        let scale = profile.scale
        #expect(scale.values.count == 16)
        #expect(scale.values.first == .integer(0) && scale.values.last == .integer(15))
        #expect(scale.isValid(.integer(15)) && !scale.isValid(.integer(16)) && !scale.isValid(.integer(-1)))
        #expect(!scale.isValid(.rational(Rational(21, 2)!)))     // only whole points are official
        #expect(scale.normalized(.integer(0)) == 0)
        #expect(scale.normalized(.integer(15)) == 1)
        #expect(scale.normalized(.integer(9)) == 0.6)
    }

    @Test func fourHalfYearsAndThreeLevels() {   // R-03
        #expect(profile.termTemplate.terms.map(\.index) == [1, 2, 3, 4])
        #expect(profile.courseLevels.map(\.key) == ["lf", "basis", "wahl"])
    }

    // MARK: Assessment kinds and estimates (D-03)

    @Test func kindsCarryTheDefaultWeights() {
        func weight(_ key: String) -> Rational? { profile.assessmentKind(key)?.defaultWeight }
        #expect(weight(Kind.klausur) == 1)
        #expect(weight(Kind.test) == Rational(1, 2)!)
        #expect(weight(Kind.gfs) == 1)
        #expect(weight(Kind.other) == 1)
        #expect(profile.assessmentKinds.map(\.key) == Kind.all)
        let finals = profile.assessmentKinds.filter(\.isFinalExam).map(\.key)
        #expect(finals == [Kind.written, Kind.kommunikation, Kind.practical, Kind.oral,
                           Kind.oralAdditional, Kind.oralPractical])
        #expect(profile.assessmentKinds.allSatisfy { $0.isStudyTarget })
    }

    func graded(_ kind: String, _ points: Int, weight: Rational? = nil, cancelled: Bool = false) -> Assessment {
        Assessment(subjectID: SubjectID(), kindKey: kind, date: t0, weight: weight,
                   grade: .integer(points), isCancelled: cancelled)
    }

    func estimate(_ assessments: [Assessment]) -> Rational? {
        profile.termEstimate(profile.estimateInput(for: assessments))?.value
    }

    @Test func estimateWithDefaultWeightsIsExact() {
        // Klausur 11 (×1), Test 8 (×0.5), GFS 13 (×1): 28 / 2.5 = 56/5 = 11.2
        #expect(estimate([graded(Kind.klausur, 11), graded(Kind.test, 8), graded(Kind.gfs, 13)])
                == Rational(56, 5)!)
        // Klausur 10, Test 11, Test 12: (10 + 5.5 + 6) / 2 = 43/4 = 10.75
        #expect(estimate([graded(Kind.klausur, 10), graded(Kind.test, 11), graded(Kind.test, 12)])
                == Rational(43, 4)!)
        // Three Klausuren 10, 11, 11: 32/3, not a rounded decimal.
        #expect(estimate([graded(Kind.klausur, 10), graded(Kind.klausur, 11), graded(Kind.klausur, 11)])
                == Rational(32, 3)!)
        // "Other" counts like a Klausur.
        #expect(estimate([graded(Kind.other, 7), graded(Kind.klausur, 10)]) == Rational(17, 2)!)
    }

    @Test func estimateUsesOwnWeightAndSkipsWhatDoesNotBelong() {
        let ungraded = Assessment(subjectID: SubjectID(), kindKey: Kind.klausur, date: t0)
        let assessments = [
            graded(Kind.klausur, 12),
            graded(Kind.test, 6, weight: Rational(2)),        // own weight beats the default
            graded(Kind.klausur, 0, cancelled: true),         // cancelled
            graded(Kind.written, 3),                          // Abitur exam: never in a half-year
            graded("unknown.kind", 1),                        // not this profile's kind
            ungraded,
        ]
        // (12 + 2·6) / 3 = 8
        #expect(estimate(assessments) == 8)
        #expect(estimate([graded(Kind.written, 10)]) == nil)
    }

    // MARK: Catalog (V-13, V-07, V-10)

    @Test func catalogKeysAreUniqueAndTagsWellFormed() {
        let catalog = profile.subjectCatalog
        #expect(Set(catalog.map(\.key)).count == catalog.count)
        let knownTags: Set<String> = [
            Tag.aufgabenfeld1, Tag.aufgabenfeld2, Tag.aufgabenfeld3, Tag.noAufgabenfeld, Tag.pflicht,
            Tag.wahl, Tag.fremdsprache, Tag.fremdspracheSpaet, Tag.naturwissenschaft, Tag.nwtInformatik,
            Tag.kunstMusik, Tag.deutsch, Tag.mathematik, Tag.geschichte, Tag.geoGK, Tag.sport, Tag.lut,
            Tag.wirtschaft, Tag.max2Courses,
        ]
        for subject in catalog {
            #expect(subject.tags.isSubset(of: knownTags), "\(subject.key)")
            #expect(subject.tags.intersection(Tag.aufgabenfelder).count == 1, "\(subject.key): one Aufgabenfeld")
            #expect(subject.tags.intersection([Tag.pflicht, Tag.wahl]).count == 1, "\(subject.key): pflicht xor wahl")
            #expect(!(subject.tags.contains(Tag.fremdsprache) && subject.tags.contains(Tag.fremdspracheSpaet)))
        }
    }

    func keys(tagged tag: String) -> Set<String> {
        Set(profile.subjectCatalog.filter { $0.tags.contains(tag) }.map(\.key))
    }

    @Test func catalogMatchesTheDocumentedDefaults() {
        // V-07: only these are limited to two courses.
        #expect(keys(tagged: Tag.max2Courses) == [
            Key.darstellendeGeometrie, Key.astronomie, Key.geologie, Key.philosophie, Key.psychologie,
        ])
        // V-10: NwT and Informatik may be the second science; neither is a natural science.
        #expect(keys(tagged: Tag.nwtInformatik) == [Key.nwt, Key.informatik])
        #expect(keys(tagged: Tag.naturwissenschaft) == [Key.physik, Key.chemie, Key.biologie])
        #expect(keys(tagged: Tag.kunstMusik) == [Key.bildendeKunst, Key.musik])
        #expect(keys(tagged: Tag.geoGK) == [Key.geographie, Key.gemeinschaftskunde])
        #expect(keys(tagged: Tag.fremdspracheSpaet) == [Key.spanischSpaet, Key.italienischSpaet, Key.russischSpaet])
        // V-13: Aufgabenfelder.
        #expect(keys(tagged: Tag.noAufgabenfeld) == [Key.sport, Key.seminarkurs])
        #expect(keys(tagged: Tag.aufgabenfeld2) == [
            Key.geschichte, Key.geographie, Key.gemeinschaftskunde, Key.wirtschaft, Key.religionEv,
            Key.religionKath, Key.ethik, Key.philosophie, Key.psychologie,
        ])
        #expect(keys(tagged: Tag.aufgabenfeld3) == [
            Key.mathematik, Key.physik, Key.chemie, Key.biologie, Key.nwt, Key.informatik,
            Key.vkMathematik, Key.darstellendeGeometrie, Key.astronomie, Key.geologie,
        ])
        #expect(keys(tagged: Tag.wahl) == [
            Key.spanischSpaet, Key.italienischSpaet, Key.russischSpaet, Key.vkSprache,
            Key.literaturTheater, Key.philosophie, Key.psychologie, Key.vkMathematik,
            Key.darstellendeGeometrie, Key.astronomie, Key.geologie, Key.seminarkurs,
        ])
    }

    @Test func fixtureSubjectsAreInTheCatalog() {   // F1 and F2 (PLAN §6.6)
        for key in [Key.deutsch, Key.physik, Key.sport, Key.englisch, Key.musik, Key.geschichte,
                    Key.gemeinschaftskunde, Key.geographie, Key.religionEv, Key.mathematik, Key.biologie,
                    Key.literaturTheater, Key.nwt, Key.ethik, Key.bildendeKunst, Key.darstellendeGeometrie] {
            #expect(profile.catalogEntry(key) != nil, "\(key)")
        }
    }

    // MARK: State (§5.5)

    @Test func defaultStateIsCohort2028AndEmpty() throws {
        let state = try profile.state(of: profile.makeSelection())
        #expect(state == AbiturBWState())
        #expect(state.cohort == 2028 && state.stateVersion == 1)
        #expect(state.oralSubjects.isEmpty && state.besondereLernleistung == nil)
    }

    @Test func stateRoundTripsThroughAStoredWorkspace() throws {
        let deutsch = SubjectID(), englisch = SubjectID(), term = TermID()
        let state = AbiturBWState(
            oralSubjects: [deutsch, englisch],
            besondereLernleistung: BesondereLernleistung(
                courseResults: [12, 13], documentation: 11, colloquium: 14, placement: .blockII),
            projectionOverrides: [CourseKey(subjectID: deutsch, termID: term): 9],
            examAssumptions: [englisch: ExamAssumption(points: [Kind.oral: 10])])
        let selection = profile.storing(state, in: profile.makeSelection())

        let workspace = Workspace(profile: selection, trackingStartedAt: t0)
        let data = try JSONCoding.makeEncoder().encode(workspace)
        let json = String(decoding: data, as: UTF8.self)
        #expect(json.contains("\"\(deutsch.rawValue.uuidString)/\(term.rawValue.uuidString)\" : 9"))
        let decoded = try JSONCoding.makeDecoder().decode(Workspace.self, from: data)
        #expect(try profile.state(of: decoded.profile) == state)
    }

    @Test func stateErrorsAreReported() throws {
        let base = profile.makeSelection()
        #expect(throws: AbiturBWStateError.unsupportedCohort(2029)) {   // V-12
            try profile.state(of: profile.storing(AbiturBWState(cohort: 2029), in: base))
        }
        #expect(throws: AbiturBWStateError.tooNew(2)) {
            try profile.state(of: profile.storing(AbiturBWState(stateVersion: 2), in: base))
        }
        var other = base
        other.rulesetVersion = "abitur-2029"
        #expect(throws: AbiturBWStateError.wrongProfile) { try profile.state(of: other) }
        var broken = base
        broken.state = Data(#"{"stateVersion":1}"#.utf8)
        #expect(throws: AbiturBWStateError.unreadable) { try profile.state(of: broken) }
    }

    // MARK: Registry and store

    @Test func shippedRegistryFindsTheProfileByIDAndRuleSet() {
        let selection = profile.makeSelection()
        #expect(ProfileRegistry.shipped.profile(for: selection)?.descriptor.id == "de.bw.gymnasium")
        var later = selection
        later.rulesetVersion = "abitur-2029"
        #expect(ProfileRegistry.shipped.profile(for: later) == nil)
    }

    @Test func workspaceCanBeCreatedSavedAndReloaded() async throws {
        try await withTemporaryDirectory { dir in
            var workspace = profile.makeWorkspace(trackingStartedAt: t0)
            #expect(workspace.terms.count == 4)
            let mathe = Subject(name: "Mathe", catalogKey: Key.mathematik)
            let geo = Subject(name: "Geo", catalogKey: Key.geographie)
            workspace.subjects = [mathe, geo]
            workspace.enrollments = workspace.terms.flatMap { term in
                [Enrollment(subjectID: mathe.id, termID: term.id, levelKey: AbiturBWKeys.Level.leistungsfach),
                 Enrollment(subjectID: geo.id, termID: term.id, levelKey: AbiturBWKeys.Level.leistungsfach)]
            }
            workspace.assessments = [
                Assessment(subjectID: mathe.id, termID: workspace.terms[0].id, kindKey: Kind.klausur,
                           date: t0, grade: .integer(15)),
            ]
            workspace.profile = profile.storing(AbiturBWState(oralSubjects: [geo.id]), in: workspace.profile)

            let clock = FixedClock(now: t0, timeZone: TimeZone(identifier: "Europe/Berlin")!)
            let store = Store(directory: dir, clock: clock)   // the shipped registry
            _ = try await store.load()
            try await store.save(workspace)
            let reloaded = try await Store(directory: dir, clock: clock).load()
            #expect(reloaded == .loaded(workspace))
        }
    }
}
