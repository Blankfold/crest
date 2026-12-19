import Foundation

private typealias Level = AbiturBWKeys.Level
private typealias Tag = AbiturBWKeys.Tag
private typealias Rules = AbiturBWRules

/// Setup checks (R-04, R-13, plus what the calculation needs from R-06, R-18 and V-07).
/// Errors make the calculation impossible or break an exam-subject rule; warnings don't.
/// Only R-13 errors block finishing the setup (M6): the others can be put right later.
/// Checks that need a decision not yet made (an oral subject not chosen yet) only report an
/// error once it can no longer be met.
enum AbiturBWSetup {
    static func issues(_ plan: AbiturBWPlan) -> [SetupIssue] {
        var issues: [SetupIssue] = []
        func error(_ message: LocalizedStringResource, _ refs: [String], _ subjects: [SubjectID] = []) {
            issues.append(SetupIssue(severity: .error, message: message, ruleRefs: refs, subjectIDs: subjects,
                                     blocksSetup: refs.contains("R-13")))
        }
        func warning(_ message: LocalizedStringResource, _ refs: [String], _ subjects: [SubjectID] = []) {
            issues.append(SetupIssue(severity: .warning, message: message, ruleRefs: refs, subjectIDs: subjects))
        }

        // R-04: three Leistungsfächer in all four half-years; two of them core subjects.
        let leistungsfaecher = plan.leistungsfaecher
        if leistungsfaecher.count != Rules.leistungsfachCount {
            error(Messages.leistungsfachCount, ["R-04", "R-13"], leistungsfaecher.map(\.id))
        }
        let partial = leistungsfaecher.filter {
            $0.courses(at: Level.leistungsfach).count != Rules.fullSubjectCourseCount
        }
        if !partial.isEmpty {
            error(Messages.leistungsfachHalfYears, ["R-04"], partial.map(\.id))
        }
        if leistungsfaecher.count == Rules.leistungsfachCount,
            leistungsfaecher.filter(Rules.isCoreLeistungsfach).count < Rules.coreLeistungsfachMinimum {
            warning(Messages.leistungsfachCore, ["R-04"], leistungsfaecher.map(\.id))
        }

        // R-13: the oral subjects themselves.
        let oralIDs = plan.uniqueOralSubjects
        if oralIDs.count > Rules.oralExamSubjectCount {
            error(Messages.oralTooMany, ["R-13"], oralIDs)
        }
        var orals: [AbiturBWPlan.Subject] = []
        for id in oralIDs {
            guard let subject = plan.subject(id) else {
                error(Messages.oralNotEligible, ["R-13"], [id])
                continue
            }
            if subject.isLeistungsfach {
                error(Messages.oralIsLeistungsfach, ["R-13"], [id])
            } else if !Rules.isEligibleOralSubject(subject) {
                error(Messages.oralNotEligible, ["R-13"], [id])
            } else if subject.has(Tag.geoGK), subject.halfYears.count < Rules.geoGKOralHalfYears {
                error(Messages.oralGeoGKHalfYears, ["R-13"], [id])
            } else {
                orals.append(subject)
            }
        }
        let placement = plan.besondereLernleistung?.placement
        let bllFillsSlot = placement == .blockII && oralIDs.count < Rules.oralExamSubjectCount
        if oralIDs.count + (bllFillsSlot ? 1 : 0) < Rules.oralExamSubjectCount {
            warning(Messages.oralMissing, ["R-13"])
        }

        let structureValid = leistungsfaecher.count == Rules.leistungsfachCount && partial.isEmpty
            && oralIDs.count <= Rules.oralExamSubjectCount && orals.count == oralIDs.count
        guard structureValid else { return issues + max2CoursesWarnings(plan) }

        // R-13: Deutsch, Mathematik and all three Aufgabenfelder among the exam subjects,
        // counting the oral slots still open. A BLL in Block II covers none of them.
        let examSubjects = leistungsfaecher + orals
        let openSlots = Rules.oralExamSubjectCount - orals.count - (bllFillsSlot ? 1 : 0)
        let missingCompulsory = Rules.compulsoryExamSubjectTags.filter { tag in
            !examSubjects.contains { $0.has(tag) }
        }
        if missingCompulsory.count > openSlots {
            error(Messages.examDeutschMathematik, ["R-13"])
        } else {
            var covered = Set(examSubjects.compactMap(\.aufgabenfeld))
            for tag in missingCompulsory {
                if let field = aufgabenfeld(ofSubjectTagged: tag) { covered.insert(field) }
            }
            let missingFields = Rules.requiredAufgabenfelder.filter { !covered.contains($0) }
            if missingCompulsory.count + missingFields.count > openSlots {
                error(Messages.examAufgabenfelder, ["R-13"])
            }
        }

        // R-18: a BLL fixed in Block II must be able to replace one of two oral subjects.
        var oralChoices = [orals.map(\.id)]
        if placement == .blockII, orals.count == Rules.oralExamSubjectCount {
            let replaceable = orals.filter { Rules.canBLLReplace($0, among: examSubjects) }
            if replaceable.isEmpty {
                error(Messages.bllBlockII, ["R-18"], orals.map(\.id))
            } else {
                oralChoices = replaceable.map { replaced in orals.filter { $0.id != replaced.id }.map(\.id) }
            }
        }

        // R-06 and the 40-course limit (R-13).
        let slots = Rules.countedCourseCount - (placement == .blockI ? Rules.bllCourseCount : 0)
        var smallest: Int?
        var unmet: [AbiturBWRequirement] = []
        for choice in oralChoices {
            let sets = AbiturBWRequirements.mandatorySets(plan, oralExamSubjects: choice, points: nil)
            unmet = sets.unmet
            for option in sets.options { smallest = min(smallest ?? option.count, option.count) }
        }
        if let smallest {
            if smallest > slots {
                error(Messages.examOver40, ["R-06", "R-13"], orals.map(\.id))
            } else if plan.courses.count < slots {
                error(Messages.notEnoughCourses, ["R-06"])
            }
        } else {
            for requirement in unmet {
                error(Messages.requirement(requirement), ["R-06"])
            }
        }
        return issues + max2CoursesWarnings(plan)
    }

    /// V-07: a `max2courses` subject can only be taken for two half-years.
    private static func max2CoursesWarnings(_ plan: AbiturBWPlan) -> [SetupIssue] {
        let tooMany = plan.subjects.filter { $0.has(Tag.max2Courses) && $0.courses.count > 2 }
        guard !tooMany.isEmpty else { return [] }
        return [SetupIssue(severity: .warning, message: Messages.max2Courses, ruleRefs: ["V-07"],
                           subjectIDs: tooMany.map(\.id))]
    }

    /// The Aufgabenfeld of the catalog subject with `tag` (Deutsch, Mathematik).
    private static func aufgabenfeld(ofSubjectTagged tag: String) -> String? {
        guard let entry = Rules.subjectCatalog.first(where: { $0.tags.contains(tag) }) else { return nil }
        return Rules.requiredAufgabenfelder.first { entry.tags.contains($0) }
    }
}

extension AbiturBWProfile {
    /// Setup checks (R-04, R-13, R-06, R-18, V-07). A workspace whose profile state can't be
    /// read has none here: the store reports that.
    public func setupIssues(_ workspace: Workspace) -> [SetupIssue] {
        guard let plan = try? plan(for: workspace) else { return [] }
        return AbiturBWSetup.issues(plan)
    }
}

private enum Messages {
    static let leistungsfachCount = LocalizedStringResource(
        "abiturbw.setup.lf.count", defaultValue: "Choose exactly three advanced courses.")
    static let leistungsfachHalfYears = LocalizedStringResource(
        "abiturbw.setup.lf.halfYears", defaultValue: "An advanced course is taken in all four half-years.")
    static let leistungsfachCore = LocalizedStringResource(
        "abiturbw.setup.lf.core",
        defaultValue: "Two of the three advanced courses must be German, Mathematics, a foreign language begun by year 8 at the latest, or a natural science.")
    static let oralTooMany = LocalizedStringResource(
        "abiturbw.setup.oral.tooMany", defaultValue: "Choose at most two oral exam subjects.")
    static let oralIsLeistungsfach = LocalizedStringResource(
        "abiturbw.setup.oral.leistungsfach",
        defaultValue: "An advanced course is already a written exam subject and can't also be an oral one.")
    static let oralNotEligible = LocalizedStringResource(
        "abiturbw.setup.oral.notEligible", defaultValue: "This subject can't be an oral exam subject.")
    static let oralGeoGKHalfYears = LocalizedStringResource(
        "abiturbw.setup.oral.geoGKHalfYears",
        defaultValue: "Geography or Civics can only be an oral exam subject if it is taken in all four half-years.")
    static let oralMissing = LocalizedStringResource(
        "abiturbw.setup.oral.missing", defaultValue: "Choose your two oral exam subjects.")
    static let examDeutschMathematik = LocalizedStringResource(
        "abiturbw.setup.exam.deutschMathematik", defaultValue: "German and Mathematics must both be exam subjects.")
    static let examAufgabenfelder = LocalizedStringResource(
        "abiturbw.setup.exam.aufgabenfelder",
        defaultValue: "Your exam subjects must cover all three subject areas: languages and arts, social sciences, and mathematics and sciences.")
    static let examOver40 = LocalizedStringResource(
        "abiturbw.setup.exam.over40", defaultValue: "With these exam subjects, more than 40 courses would have to count.")
    static let bllBlockII = LocalizedStringResource(
        "abiturbw.setup.bll.blockII",
        defaultValue: "The special learning achievement can only replace an oral exam subject other than German or Mathematics, and only if all three subject areas stay covered.")
    static let notEnoughCourses = LocalizedStringResource(
        "abiturbw.setup.blockI.notEnoughCourses", defaultValue: "At least 40 courses are needed.")
    static let max2Courses = LocalizedStringResource(
        "abiturbw.setup.max2courses", defaultValue: "This subject can be taken for at most two half-years.")

    static func requirement(_ requirement: AbiturBWRequirement) -> LocalizedStringResource {
        switch requirement {
        case .deutsch:
            LocalizedStringResource("abiturbw.setup.blockI.deutsch",
                                    defaultValue: "German must be taken in all four half-years.")
        case .mathematik:
            LocalizedStringResource("abiturbw.setup.blockI.mathematik",
                                    defaultValue: "Mathematics must be taken in all four half-years.")
        case .geschichte:
            LocalizedStringResource("abiturbw.setup.blockI.geschichte",
                                    defaultValue: "History must be taken in all four half-years.")
        case .foreignLanguage:
            LocalizedStringResource(
                "abiturbw.setup.blockI.foreignLanguage",
                defaultValue: "Take a foreign language begun by year 8 at the latest in all four half-years.")
        case .naturalScience:
            LocalizedStringResource(
                "abiturbw.setup.blockI.naturalScience",
                defaultValue: "Take a natural science (Physics, Chemistry or Biology) in all four half-years.")
        case .secondForeignLanguageOrScience:
            LocalizedStringResource(
                "abiturbw.setup.blockI.secondForeignLanguageOrScience",
                defaultValue: "Take two foreign languages, two natural sciences, or a natural science and Computer Science or Science and Technology, each in all four half-years.")
        case .kunstMusik:
            LocalizedStringResource("abiturbw.setup.blockI.kunstMusik",
                                    defaultValue: "Take Art or Music for at least two half-years.")
        case .notEnoughCourses:
            notEnoughCourses
        case .tooManyMandatoryCourses:
            examOver40
        case .bllCannotReplaceOralSubject:
            bllBlockII
        }
    }
}
