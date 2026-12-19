import Foundation

private typealias Kind = AbiturBWKeys.Kind
private typealias Rules = AbiturBWRules
private typealias CheckID = AbiturBWCheck.ID

/// Builds the generic report (PLAN §5.4, §7.3) from an `AbiturBWProjection`:
///
/// - section `blockI`: subjects × half-years; each cell is the course value with its state
///   (D-43: official whole points, "≈" estimate with one decimal, projected whole points,
///   missing), counted or not counted by the optimizer's choice (×2 for a doubled
///   Leistungsfach); totals P and E_I (and the BLL when it counts in Block I);
/// - section `blockII`: the exam subjects × the exam parts that occur, plus the ×4 result;
///   a BLL in Block II as its own row; total E_II;
/// - section `total`: Gesamtpunktzahl and Durchschnittsnote, which is also the headline;
/// - the checks of R-12 and R-19 with the figure, the bound and the rule IDs; open while the
///   figure isn't known.
///
/// A figure's state is the weakest state of the values it rests on. A missing amount carries
/// the state `.projected`, which nothing reads.
///
/// Each course and exam cell says where its value comes from and why it counts or not (D-05),
/// with rule IDs; cells without a grade or result carry a `ReportAssumption` (D-04, M9).
/// `method` is "How this is calculated" with this report's figures.
enum AbiturBWReport {
    static let blockISectionID = "blockI"
    static let blockIISectionID = "blockII"
    static let totalSectionID = "total"
    static let bllRowID = "bll"

    static func make(
        _ projection: AbiturBWProjection, subjects: [Subject], termNames: [LocalizedStringResource],
        courseTerms: [AbiturBWCourse: TermID]
    ) -> QualificationReport {
        var names: [SubjectID: String] = [:]
        for subject in subjects where names[subject.id] == nil { names[subject.id] = subject.name }
        let (blockI, blockIState) = blockISection(
            projection, names: names, termNames: termNames, courseTerms: courseTerms)
        let (blockII, blockIIState) = blockIISection(projection, names: names)
        let outcome = projection.outcome
        let state = ValueState.weakest([blockIState, blockIIState])

        let grade = ReportValue(
            label: .localized(Strings.grade),
            amount: outcome?.finalGrade.map { .decimal($0, fractionDigits: 1) } ?? .missing, state: state)
        let total = ReportSection(
            id: totalSectionID, title: .localized(Strings.totalTitle), columns: [], rows: [],
            totals: [
                ReportValue(label: .localized(Strings.total), amount: outcome?.total.map { .points($0) } ?? .missing,
                            state: state, outOf: Rules.totalPointsRange.upperBound),
                grade,
            ])
        return QualificationReport(
            headline: grade, sections: [blockI, blockII, total], checks: checks(outcome),
            provenance: projection.provenance, method: method(projection))
    }

    // MARK: Block I

    private static func blockISection(
        _ projection: AbiturBWProjection, names: [SubjectID: String], termNames: [LocalizedStringResource],
        courseTerms: [AbiturBWCourse: TermID]
    ) -> (ReportSection, ValueState) {
        let outcome = projection.outcome
        let counted = outcome?.selection.counted ?? [:]
        let doubled = outcome?.selection.doubled ?? []
        let state = ValueState.weakest(counted.keys.compactMap { projection.course($0).value.state })

        let rows = projection.plan.subjects.map { subject in
            ReportRow(
                id: subject.id.rawValue.uuidString, label: .verbatim(names[subject.id] ?? ""),
                note: doubled.contains(subject.id) ? .localized(Strings.doubled) : nil,
                cells: Rules.halfYears.map { halfYear -> ReportCell? in
                    guard subject.levels[halfYear] != nil else { return nil }
                    let course = AbiturBWCourse(subject.id, halfYear: halfYear)
                    let value = projection.course(course)
                    let counting: ReportCell.Counting = outcome == nil
                        ? .notApplicable : counted[course] != nil ? .counted : .notCounted
                    let isDoubled = counting == .counted && doubled.contains(subject.id)
                    var details = source(of: value).map { [$0] } ?? []
                    if let reason = counted[course] {
                        details.append(Strings.reason(reason))
                        if isDoubled { details.append(Strings.doubledNote) }
                    } else if counting == .notCounted {
                        details.append(Strings.notCountedNote)
                    }
                    return ReportCell(
                        amount: amount(value), state: value.value.state ?? .projected, counting: counting,
                        multiplier: isDoubled ? 2 : 1, details: details,
                        assumption: courseAssumption(value, term: courseTerms[course], projection: projection, course: course))
                })
        }

        var totals: [ReportValue] = []
        if outcome?.bllPlacement == .blockI,
            let note = projection.plan.besondereLernleistung.flatMap(Rules.bllGesamtnote) {
            totals.append(ReportValue(label: .localized(Strings.bllBlockI), amount: .points(note), state: .official,
                                      outOf: Rules.pointsRange.upperBound))
        }
        totals.append(ReportValue(
            label: .localized(Strings.countedPoints),
            amount: outcome.map { .points($0.blockI.weightedPoints) } ?? .missing, state: state))
        totals.append(ReportValue(
            label: .localized(Strings.blockI), amount: outcome.map { .points($0.blockI.result) } ?? .missing,
            state: state, outOf: Rules.blockIMaximum))

        let section = ReportSection(
            id: blockISectionID, title: .localized(Strings.blockITitle), columns: termNames.map { .localized($0) },
            rows: rows, totals: totals)
        return (section, state)
    }

    /// Where a course value comes from; nothing for an official grade.
    private static func source(of value: AbiturBWCourseValue) -> ReportNote? {
        switch value.value {
        case .official: nil
        case .estimate: value.points.map(Strings.estimateNote(points:))
        case .projected(_, .override): Strings.assumptionNote
        case .projected(_, .subjectAverage): Strings.averageNote
        case .missing: Strings.missingNote
        }
    }

    /// Only a course with neither an official grade nor graded work can be assumed (D-04: an
    /// override never replaces an estimate), and only while missing values are projected.
    private static func courseAssumption(
        _ value: AbiturBWCourseValue, term: TermID?, projection: AbiturBWProjection, course: AbiturBWCourse
    ) -> ReportAssumption? {
        guard projection.policy == .projectMissing, let term else { return nil }
        let key = AbiturBWAssumption.course(CourseKey(subjectID: course.subjectID, termID: term)).key
        switch value.value {
        case .official, .estimate: return nil
        case .projected(_, .override):
            return ReportAssumption(key: key, value: value.points.map { .integer($0) })
        case .projected(_, .subjectAverage), .missing: return ReportAssumption(key: key, value: nil)
        }
    }

    /// D-43: official and projected values are whole points; an estimate shows its exact value
    /// (one decimal, D-03) although the calculation uses it rounded.
    private static func amount(_ value: AbiturBWCourseValue) -> ReportAmount {
        switch value.value {
        case .official(let grade): .grade(grade)
        case .estimate(let estimate): .decimal(estimate.value, fractionDigits: 1)
        case .projected: value.points.map { .grade(.integer($0)) } ?? .missing
        case .missing: .missing
        }
    }

    // MARK: Block II

    private static func blockIISection(
        _ projection: AbiturBWProjection, names: [SubjectID: String]
    ) -> (ReportSection, ValueState) {
        let outcome = projection.outcome
        let examSubjects = projection.examSubjects
        let kinds = Kind.examParts.filter { kind in
            examSubjects.contains { $0.parts[kind] != nil || $0.missingParts.contains(kind) }
        }
        var replaced: SubjectID?
        if case .blockII(let subject)? = outcome?.bllPlacement { replaced = subject }
        let known = outcome?.blockII != nil

        var rows = examSubjects.map { subject in
            let isReplaced = subject.subjectID == replaced
            let counting: ReportCell.Counting = known ? (isReplaced ? .notCounted : .counted) : .notApplicable
            let parts = kinds.map { kind -> ReportCell? in
                let assumption = projection.policy == .projectMissing
                    ? ReportAssumption(
                        key: AbiturBWAssumption.examPart(subject.subjectID, kind: kind).key,
                        value: subject.parts[kind].flatMap { $0.source == .assumption ? .integer($0.points) : nil })
                    : nil
                if let part = subject.parts[kind] {
                    let note: ReportNote? = switch part.source {
                    case .result: nil
                    case .assumption: Strings.assumptionNote
                    case .subjectAverage: Strings.averageNote
                    }
                    return ReportCell(
                        amount: .grade(.integer(part.points)), state: part.state, counting: .notApplicable,
                        details: note.map { [$0] } ?? [], assumption: part.source == .result ? nil : assumption)
                }
                return subject.missingParts.contains(kind)
                    ? ReportCell(amount: .missing, state: .projected, counting: .notApplicable,
                                 details: [Strings.missingNote], assumption: assumption)
                    : nil
            }
            let result = ReportCell(
                amount: subject.result.map { .points($0) } ?? .missing, state: subject.state, counting: counting,
                details: [isReplaced ? Strings.replacedNote : Strings.examResultNote(subject)])
            let note = isReplaced ? Strings.replacedByBLL : subject.role == .written ? Strings.written : Strings.oral
            return ReportRow(
                id: subject.subjectID.rawValue.uuidString, label: .verbatim(names[subject.subjectID] ?? ""),
                note: .localized(note), cells: parts + [result])
        }
        if case .blockII? = outcome?.bllPlacement,
            let note = projection.plan.besondereLernleistung.flatMap(Rules.bllGesamtnote) {
            rows.append(ReportRow(
                id: bllRowID, label: .localized(Strings.bll),
                cells: kinds.map { _ in nil } + [ReportCell(
                    amount: .points(AbiturBWBlockII.bllResult(gesamtnote: note)), state: .official,
                    counting: .counted, details: [Strings.bllBlockIINote])]))
        }

        let state = ValueState.weakest(examSubjects.filter { $0.subjectID != replaced }.map(\.state))
        let section = ReportSection(
            id: blockIISectionID, title: .localized(Strings.blockIITitle),
            columns: kinds.map { .localized(Strings.part($0)) } + [.localized(Strings.partResult)],
            rows: rows,
            totals: [ReportValue(
                label: .localized(Strings.blockII), amount: outcome?.blockII.map { .points($0.result) } ?? .missing,
                state: state, outOf: Rules.blockIIMaximum)])
        return (section, state)
    }

    // MARK: How this is calculated

    /// The steps of the calculation (§7.3), with this report's figures once they are known.
    static func method(_ projection: AbiturBWProjection) -> [ReportNote] {
        let outcome = projection.outcome
        var notes = [Strings.methodSelection, Strings.methodBlockI]
        if let outcome {
            notes.append(Strings.methodBlockIFigures(
                weightedPoints: outcome.blockI.weightedPoints, result: outcome.blockI.result))
        }
        if outcome?.bllPlacement == .blockI { notes.append(Strings.methodBLLBlockI) }
        notes.append(Strings.methodBlockII)
        let parts = Set(projection.examSubjects.flatMap { $0.parts.keys + $0.missingParts })
        if parts.contains(Kind.kommunikation) { notes.append(Strings.methodForeignLanguage) }
        if parts.contains(Kind.practical) { notes.append(Strings.methodPractical) }
        if parts.contains(Kind.oralPractical) { notes.append(Strings.methodOralPractical) }
        if case .blockII? = outcome?.bllPlacement { notes.append(Strings.methodBLLBlockII) }
        notes.append(Strings.methodTotal)
        if let outcome, let blockII = outcome.blockII, let total = outcome.total {
            notes.append(Strings.methodTotalFigures(blockI: outcome.blockI.result, blockII: blockII.result, total: total))
        }
        notes.append(Strings.methodNoCompensation)
        notes.append(Strings.methodProjection)
        return notes
    }

    // MARK: Checks

    /// Every check of the rule set (R-12, R-19), in order: passed or failed with its figure,
    /// open while the block isn't calculated.
    static func checks(_ outcome: AbiturBWOutcome?) -> [PassCheck] {
        func check(_ id: CheckID, in checks: [AbiturBWCheck]?) -> PassCheck {
            let check = checks?.first { $0.id == id }
            return PassCheck(
                id: id.rawValue, status: check.map { $0.passed ? .passed : .failed } ?? .open,
                explanation: Strings.explanation(id, value: check?.value), ruleRefs: id.ruleRefs)
        }
        return CheckID.blockI.map { check($0, in: outcome?.blockI.checks) }
            + CheckID.blockII.map { check($0, in: outcome?.blockII?.checks) }
    }
}

// MARK: - Strings

private enum Strings {
    // Where a value comes from (D-03, D-04).
    static func estimateNote(points: Int) -> ReportNote {
        ReportNote(.localized(LocalizedStringResource(
            "abiturbw.source.estimate",
            defaultValue: "Estimate from this half-year's graded work. The calculation uses it as \(points) points.")))
    }

    static let assumptionNote = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.source.assumption", defaultValue: "Your assumption.")))
    static let averageNote = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.source.average",
        defaultValue: "Projected: the average of this subject's known half-years, as whole points.")))
    static let missingNote = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.source.missing",
        defaultValue: "No basis yet: no grade, no graded work and no other half-year of this subject to go by.")))

    // Why a course counts or not (D-05).
    static func reason(_ reason: AbiturBWCountReason) -> ReportNote {
        switch reason {
        case .leistungsfach:
            ReportNote(.localized(LocalizedStringResource(
                "abiturbw.reason.leistungsfach", defaultValue: "Counted: every advanced course counts.")),
                       ruleRefs: ["R-06"])
        case .deutsch:
            ReportNote(.localized(LocalizedStringResource(
                "abiturbw.reason.deutsch",
                defaultValue: "Counted: \(Rules.fullSubjectCourseCount) German courses are compulsory.")),
                       ruleRefs: ["R-06"])
        case .mathematik:
            ReportNote(.localized(LocalizedStringResource(
                "abiturbw.reason.mathematik",
                defaultValue: "Counted: \(Rules.fullSubjectCourseCount) mathematics courses are compulsory.")),
                       ruleRefs: ["R-06"])
        case .foreignLanguage:
            ReportNote(.localized(LocalizedStringResource(
                "abiturbw.reason.foreignLanguage",
                defaultValue: "Counted: \(Rules.fullSubjectCourseCount) courses in a foreign language begun by year 8 are compulsory.")),
                       ruleRefs: ["R-06"])
        case .naturalScience:
            ReportNote(.localized(LocalizedStringResource(
                "abiturbw.reason.naturalScience",
                defaultValue: "Counted: \(Rules.fullSubjectCourseCount) courses in a natural science are compulsory.")),
                       ruleRefs: ["R-06"])
        case .geschichte:
            ReportNote(.localized(LocalizedStringResource(
                "abiturbw.reason.geschichte",
                defaultValue: "Counted: \(Rules.fullSubjectCourseCount) history courses are compulsory.")),
                       ruleRefs: ["R-06"])
        case .geographieGemeinschaftskunde:
            ReportNote(.localized(LocalizedStringResource(
                "abiturbw.reason.geoGK",
                defaultValue: "Counted: the compulsory geography and civics courses count.")),
                       ruleRefs: ["R-06", "R-08", "V-09"])
        case .kunstMusik:
            ReportNote(.localized(LocalizedStringResource(
                "abiturbw.reason.kunstMusik",
                defaultValue: "Counted: \(Rules.kunstMusikCourseCount) courses in art or music are compulsory; these are the best ones.")),
                       ruleRefs: ["R-06", "R-07"])
        case .oralExamSubject:
            ReportNote(.localized(LocalizedStringResource(
                "abiturbw.reason.oralExamSubject",
                defaultValue: "Counted: the courses of an oral exam subject count.")),
                       ruleRefs: ["R-06"])
        case .secondForeignLanguageOrScience:
            ReportNote(.localized(LocalizedStringResource(
                "abiturbw.reason.secondLanguageOrScience",
                defaultValue: "Counted: \(Rules.fullSubjectCourseCount) courses in a second foreign language or a second science are compulsory.")),
                       ruleRefs: ["R-06", "V-10", "V-15"])
        case .free:
            ReportNote(.localized(LocalizedStringResource(
                "abiturbw.reason.free", defaultValue: "Counted: one of the best remaining courses.")),
                       ruleRefs: ["R-06"])
        }
    }

    static let doubledNote = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.reason.doubled",
        defaultValue: "Counts twice: one of the \(Rules.doubledLeistungsfachCount) advanced courses that are doubled, chosen for the best result.")),
        ruleRefs: ["R-09"])
    static let notCountedNote = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.reason.notCounted",
        defaultValue: "Not counted: the best legal choice of \(Rules.countedCourseCount) courses leaves it out.")),
        ruleRefs: ["R-06"])

    // Block II cells.
    static func examResultNote(_ subject: AbiturBWExamSubjectValues) -> ReportNote {
        var refs = ["R-14"]
        let kinds = Set(subject.parts.keys).union(subject.missingParts)
        if kinds.contains(Kind.kommunikation) { refs += ["R-15", "V-02", "V-03"] }
        if kinds.contains(Kind.practical) { refs += ["R-16", "V-04"] }
        if kinds.contains(Kind.oralPractical) { refs += ["R-17", "V-05"] }
        if subject.role == .oral, kinds.contains(Kind.oralAdditional) { refs.append("V-17") }
        return ReportNote(.localized(LocalizedStringResource(
            "abiturbw.reason.examResult",
            defaultValue: "Counts \(Rules.examSubjectWeight) times in Block II, rounded half up at the end.")),
            ruleRefs: refs)
    }

    static let replacedNote = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.reason.replaced",
        defaultValue: "Not counted: the special learning achievement takes this exam subject's place.")),
        ruleRefs: ["R-18", "V-08"])
    static let bllBlockIINote = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.reason.bllBlockII",
        defaultValue: "The special learning achievement counts in place of an oral exam subject, \(Rules.examSubjectWeight) times its overall grade.")),
        ruleRefs: ["R-18", "V-08", "V-11"])

    // How this is calculated (§7.3).
    static let methodSelection = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.method.selection",
        defaultValue: "Block I counts \(Rules.countedCourseCount) courses: every advanced course, the compulsory courses and the courses of the oral exam subjects, then the best of the rest. Steady picks the courses and the \(Rules.doubledLeistungsfachCount) advanced courses that count twice so that the result is as good as the rules allow. You make this choice yourself after the last half-year; Steady's is a suggestion.")),
        ruleRefs: ["R-06", "R-09", "R-22"])
    static let methodBlockI = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.method.blockI",
        defaultValue: "Block I = P × \(Rules.countedCourseCount) ÷ \(Rules.blockIWeightedCourseCount), rounded half up. P is the sum of the counted courses' points, with the doubled advanced courses twice.")),
        ruleRefs: ["R-10", "V-01"])

    static func methodBlockIFigures(weightedPoints: Int, result: Int) -> ReportNote {
        ReportNote(.localized(LocalizedStringResource(
            "abiturbw.method.blockI.figures",
            defaultValue: "Here: \(weightedPoints) × \(Rules.countedCourseCount) ÷ \(Rules.blockIWeightedCourseCount), rounded, is \(result) points.")),
            ruleRefs: ["R-10", "V-01"])
    }

    static let methodBLLBlockI = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.method.bll.blockI",
        defaultValue: "The special learning achievement counts as \(Rules.bllCourseCount) of the courses, its overall grade twice. Its overall grade is half the two half-year courses plus a quarter each of the colloquium and the documentation, rounded half up.")),
        ruleRefs: ["R-11", "V-11", "V-14"])
    static let methodBlockII = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.method.blockII",
        defaultValue: "Block II: each of the five exam subjects counts \(Rules.examSubjectWeight) times. A written or an oral exam alone gives \(Rules.examSubjectWeight) × its result. A written exam with an additional oral exam gives \(Rules.examSubjectWeight) × (2 × written + oral) ÷ 3; an oral exam with an additional one gives \(Rules.examSubjectWeight) × the mean of both. Only the end result is rounded, half up.")),
        ruleRefs: ["R-14", "V-17"])
    static let methodForeignLanguage = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.method.foreignLanguage",
        defaultValue: "In a modern foreign language the written result is (\(Rules.foreignLanguageWrittenWeight) × written + \(Rules.kommunikationWeight) × speaking) ÷ \(Rules.foreignLanguageWrittenWeight + Rules.kommunikationWeight), not rounded.")),
        ruleRefs: ["R-15", "V-02", "V-03"])
    static let methodPractical = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.method.practical",
        defaultValue: "In art, music or sport as a written subject, the written and the practical part count equally, not rounded.")),
        ruleRefs: ["R-16", "V-04"])
    static let methodOralPractical = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.method.oralPractical",
        defaultValue: "In sport or literature and theatre as an oral subject, the oral part counts \(Rules.oralPartWeight) time and the practical part \(Rules.practicalPartWeight) times, not rounded.")),
        ruleRefs: ["R-17", "V-05"])
    static let methodBLLBlockII = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.method.bll.blockII",
        defaultValue: "The special learning achievement takes the place of an oral exam subject other than German or mathematics and counts \(Rules.examSubjectWeight) times its overall grade.")),
        ruleRefs: ["R-18", "V-08", "V-11"])
    static let methodTotal = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.method.total",
        defaultValue: "Total = Block I + Block II. The average grade comes from the official table.")),
        ruleRefs: ["R-21"])

    static func methodTotalFigures(blockI: Int, blockII: Int, total: Int) -> ReportNote {
        ReportNote(.localized(LocalizedStringResource(
            "abiturbw.method.total.figures",
            defaultValue: "Here: \(blockI) + \(blockII) = \(total) points.")),
            ruleRefs: ["R-21"])
    }

    static let methodNoCompensation = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.method.noCompensation",
        defaultValue: "Each block has to pass its own checks; a strong block can't make up for a weak one.")),
        ruleRefs: ["R-12", "R-19", "R-20"])
    static let methodProjection = ReportNote(.localized(LocalizedStringResource(
        "abiturbw.method.projection",
        defaultValue: "Values that aren't known yet: a half-year without an official grade uses the estimate from its graded work; one without graded work uses your assumption, else the average of the subject's known half-years. An exam part uses its result, else your assumption, else that average. Each of them counts as whole points, rounded half up. A subject with nothing to go by stays open.")))

    static let blockITitle = LocalizedStringResource("abiturbw.report.blockI.title", defaultValue: "Block I: courses")
    static let blockIITitle = LocalizedStringResource(
        "abiturbw.report.blockII.title", defaultValue: "Block II: Abitur exam")
    static let totalTitle = LocalizedStringResource("abiturbw.report.total.title", defaultValue: "Overall result")
    static let doubled = LocalizedStringResource("abiturbw.report.doubled", defaultValue: "×2")
    static let countedPoints = LocalizedStringResource(
        "abiturbw.report.countedPoints", defaultValue: "Points of the counted courses")
    static let blockI = LocalizedStringResource("abiturbw.report.blockI", defaultValue: "Block I")
    static let blockII = LocalizedStringResource("abiturbw.report.blockII", defaultValue: "Block II")
    static let total = LocalizedStringResource("abiturbw.report.total", defaultValue: "Total points")
    static let grade = LocalizedStringResource("abiturbw.report.grade", defaultValue: "Average grade")
    static let bll = LocalizedStringResource("abiturbw.report.bll", defaultValue: "Special learning achievement")
    static let bllBlockI = LocalizedStringResource(
        "abiturbw.report.bll.blockI", defaultValue: "Special learning achievement (counts twice)")
    static let written = LocalizedStringResource("abiturbw.report.role.written", defaultValue: "written")
    static let oral = LocalizedStringResource("abiturbw.report.role.oral", defaultValue: "oral")
    static let replacedByBLL = LocalizedStringResource(
        "abiturbw.report.role.replaced", defaultValue: "replaced by the special learning achievement")
    static let partResult = LocalizedStringResource("abiturbw.report.part.result", defaultValue: "Result (×4)")

    static func part(_ kind: String) -> LocalizedStringResource {
        switch kind {
        case Kind.written: LocalizedStringResource("abiturbw.report.part.written", defaultValue: "Written")
        case Kind.kommunikation: LocalizedStringResource("abiturbw.report.part.kommunikation", defaultValue: "Speaking")
        case Kind.practical: LocalizedStringResource("abiturbw.report.part.practical", defaultValue: "Practical")
        case Kind.oral: LocalizedStringResource("abiturbw.report.part.oral", defaultValue: "Oral")
        case Kind.oralPractical: LocalizedStringResource(
            "abiturbw.report.part.oral.practical", defaultValue: "Oral, practical part")
        default: LocalizedStringResource("abiturbw.report.part.oral.additional", defaultValue: "Additional oral")
        }
    }

    /// The check's rule in plain words, with the figure once it is known.
    static func explanation(_ id: CheckID, value: Int?) -> LocalizedStringResource {
        let below = Rules.underpointBelow
        let strong = Rules.strongExamSubjectPoints
        let minimum = Rules.examSubjectMinimumPoints
        switch (id, value) {
        case (.blockIMinimum, let value?):
            return LocalizedStringResource(
                "abiturbw.check.blockI.minimum",
                defaultValue: "Block I: \(value) points (at least \(Rules.blockIMinimum) needed).")
        case (.blockIMinimum, nil):
            return LocalizedStringResource(
                "abiturbw.check.blockI.minimum.open",
                defaultValue: "Block I: at least \(Rules.blockIMinimum) points needed.")
        case (.underpointCourses, let value?):
            return LocalizedStringResource(
                "abiturbw.check.underpoint",
                defaultValue: "Counted courses below \(below) points: \(value) (at most \(Rules.maxUnderpointCourses) allowed; a doubled course counts once).")
        case (.underpointCourses, nil):
            return LocalizedStringResource(
                "abiturbw.check.underpoint.open",
                defaultValue: "Counted courses below \(below) points: at most \(Rules.maxUnderpointCourses) allowed; a doubled course counts once.")
        case (.underpointLeistungsfachCourses, let value?):
            return LocalizedStringResource(
                "abiturbw.check.underpoint.lf",
                defaultValue: "Counted advanced courses below \(below) points: \(value) (at most \(Rules.maxUnderpointLeistungsfachCourses) allowed).")
        case (.underpointLeistungsfachCourses, nil):
            return LocalizedStringResource(
                "abiturbw.check.underpoint.lf.open",
                defaultValue: "Counted advanced courses below \(below) points: at most \(Rules.maxUnderpointLeistungsfachCourses) allowed.")
        case (.noZeroCountedCourse, let value?):
            return LocalizedStringResource(
                "abiturbw.check.zero.counted", defaultValue: "Counted courses with 0 points: \(value) (none allowed).")
        case (.noZeroCountedCourse, nil):
            return LocalizedStringResource(
                "abiturbw.check.zero.counted.open", defaultValue: "Counted courses with 0 points: none allowed.")
        case (.noZeroCompulsoryCourse, let value?):
            return LocalizedStringResource(
                "abiturbw.check.zero.compulsory",
                defaultValue: "Compulsory courses with 0 points, counted or not: \(value) (none allowed).")
        case (.noZeroCompulsoryCourse, nil):
            return LocalizedStringResource(
                "abiturbw.check.zero.compulsory.open",
                defaultValue: "Compulsory courses with 0 points, counted or not: none allowed.")
        case (.blockIIMinimum, let value?):
            return LocalizedStringResource(
                "abiturbw.check.blockII.minimum",
                defaultValue: "Block II: \(value) points (at least \(Rules.blockIIMinimum) needed).")
        case (.blockIIMinimum, nil):
            return LocalizedStringResource(
                "abiturbw.check.blockII.minimum.open",
                defaultValue: "Block II: at least \(Rules.blockIIMinimum) points needed.")
        case (.strongExamSubjects, let value?):
            return LocalizedStringResource(
                "abiturbw.check.strong",
                defaultValue: "Exam subjects with at least \(strong) points (×4): \(value) (at least \(Rules.strongExamSubjectCount) needed).")
        case (.strongExamSubjects, nil):
            return LocalizedStringResource(
                "abiturbw.check.strong.open",
                defaultValue: "Exam subjects with at least \(strong) points (×4): at least \(Rules.strongExamSubjectCount) needed.")
        case (.strongWrittenExamSubjects, let value?):
            return LocalizedStringResource(
                "abiturbw.check.strong.written",
                defaultValue: "Written exam subjects with at least \(strong) points (×4): \(value) (at least \(Rules.strongWrittenExamSubjectCount) needed).")
        case (.strongWrittenExamSubjects, nil):
            return LocalizedStringResource(
                "abiturbw.check.strong.written.open",
                defaultValue: "Written exam subjects with at least \(strong) points (×4): at least \(Rules.strongWrittenExamSubjectCount) needed.")
        case (.examSubjectMinimum, let value?):
            return LocalizedStringResource(
                "abiturbw.check.examMinimum",
                defaultValue: "Exam subjects below \(minimum) points (×4): \(value) (none allowed). A written exam with 0 points needs at least 3 in an additional oral exam; an oral exam with 0 points needs at least 2 in an additional oral exam.")
        case (.examSubjectMinimum, nil):
            return LocalizedStringResource(
                "abiturbw.check.examMinimum.open",
                defaultValue: "Exam subjects below \(minimum) points (×4): none allowed. A written exam with 0 points needs at least 3 in an additional oral exam; an oral exam with 0 points needs at least 2 in an additional oral exam.")
        }
    }
}
