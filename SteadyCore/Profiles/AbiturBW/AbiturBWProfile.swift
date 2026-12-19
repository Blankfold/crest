import Foundation

/// Abitur Baden-Württemberg, allgemein bildendes Gymnasium, rule set "abitur-2028"
/// (PLAN D-10, §6).
///
/// Scale, terms, course levels, assessment kinds, catalog and state (M2); setup checks
/// (`AbiturBWSetup`) and the calculator (`AbiturBWCalculator`, M3); the projection
/// (`AbiturBWProjection`) and the report (`AbiturBWReport`, M4).
public struct AbiturBWProfile: GradingProfile {
    public static let profileID = "de.bw.gymnasium"

    public init() {}

    public var descriptor: ProfileDescriptor {
        ProfileDescriptor(
            id: Self.profileID,
            rulesetVersion: AbiturBWRules.rulesetVersion,
            name: LocalizedStringResource(
                "abiturbw.profile.name",
                defaultValue: "Abitur Baden-Württemberg (Gymnasium, from Abitur 2028)"),
            region: "DE-BW")
    }

    /// R-01: whole points 0–15, higher is better.
    public var scale: GradeScale { Self.pointsScale }

    // The range is a valid literal, so this cannot fail.
    private static let pointsScale: GradeScale = {
        do {
            return try GradeScale(
                id: "de.points.0-15", domain: .integers(AbiturBWRules.pointsRange),
                direction: .higherIsBetter)
        } catch {
            preconditionFailure("Points scale is invalid: \(error)")
        }
    }()

    /// R-03: four Kurshalbjahre.
    public var termTemplate: TermTemplate {
        TermTemplate(names: [
            LocalizedStringResource("abiturbw.term.1", defaultValue: "Half-year 1"),
            LocalizedStringResource("abiturbw.term.2", defaultValue: "Half-year 2"),
            LocalizedStringResource("abiturbw.term.3", defaultValue: "Half-year 3"),
            LocalizedStringResource("abiturbw.term.4", defaultValue: "Half-year 4"),
        ])
    }

    /// R-03: Leistungsfach, Basisfach, Wahlbereich.
    public var courseLevels: [CourseLevel] {
        [
            CourseLevel(
                key: AbiturBWKeys.Level.leistungsfach,
                name: LocalizedStringResource("abiturbw.level.lf", defaultValue: "Advanced course")),
            CourseLevel(
                key: AbiturBWKeys.Level.basisfach,
                name: LocalizedStringResource("abiturbw.level.basis", defaultValue: "Basic course")),
            CourseLevel(
                key: AbiturBWKeys.Level.wahlbereich,
                name: LocalizedStringResource("abiturbw.level.wahl", defaultValue: "Elective")),
        ]
    }

    /// D-03 default weights (Klausur 1, Test 0.5, GFS 1, Other 1) and the Abitur exam parts
    /// (§5.5), which are final exams and never part of a half-year estimate.
    public var assessmentKinds: [AssessmentKind] {
        typealias Kind = AbiturBWKeys.Kind
        func kind(_ key: String, _ name: LocalizedStringResource, weight: Rational = .one,
                  final: Bool) -> AssessmentKind {
            AssessmentKind(key: key, name: name, defaultWeight: weight, isStudyTarget: true,
                           isFinalExam: final)
        }
        return [
            kind(Kind.klausur, LocalizedStringResource("abiturbw.kind.klausur", defaultValue: "Exam"),
                 final: false),
            kind(Kind.test, LocalizedStringResource("abiturbw.kind.test", defaultValue: "Test"),
                 weight: Rational(1, 2)!, final: false),
            kind(Kind.gfs, LocalizedStringResource("abiturbw.kind.gfs", defaultValue: "GFS (presentation)"),
                 final: false),
            kind(Kind.other, LocalizedStringResource("abiturbw.kind.other", defaultValue: "Other"),
                 final: false),
            kind(Kind.written, LocalizedStringResource(
                "abiturbw.kind.abi.written", defaultValue: "Abitur written exam"), final: true),
            kind(Kind.kommunikation, LocalizedStringResource(
                "abiturbw.kind.abi.kommunikation", defaultValue: "Abitur speaking exam"), final: true),
            kind(Kind.practical, LocalizedStringResource(
                "abiturbw.kind.abi.practical", defaultValue: "Abitur practical exam"), final: true),
            kind(Kind.oral, LocalizedStringResource(
                "abiturbw.kind.abi.oral", defaultValue: "Abitur oral exam"), final: true),
            kind(Kind.oralAdditional, LocalizedStringResource(
                "abiturbw.kind.abi.oral.additional", defaultValue: "Additional oral exam"), final: true),
            kind(Kind.oralPractical, LocalizedStringResource(
                "abiturbw.kind.abi.oral.practical", defaultValue: "Abitur oral exam, practical part"),
                 final: true),
        ]
    }

    /// V-13 (with V-07, V-10): see `AbiturBWRules.subjectCatalog`.
    public var subjectCatalog: [SubjectTemplate] { AbiturBWRules.subjectCatalog }

    public func defaultState() -> Data {
        Self.encode(AbiturBWState())
    }

    /// The Abitur report (§7.3): the projection (D-04, `projection(_:policy:)`) and the
    /// calculator's best choice, as a generic report (`AbiturBWReport`). `nil` only if the
    /// profile state can't be read.
    public func qualification(
        _ workspace: Workspace, projection policy: ProjectionPolicy, calendar: Calendar
    ) -> QualificationReport? {
        guard let projection = try? projection(workspace, policy: policy, calendar: calendar) else {
            return nil
        }
        return AbiturBWReport.make(
            projection, subjects: workspace.subjects, termNames: termTemplate.terms.map(\.name),
            courseTerms: courseTerms(workspace))
    }

    // MARK: State

    /// The profile state of `selection`.
    public func state(of selection: ProfileSelection) throws(AbiturBWStateError) -> AbiturBWState {
        guard matches(selection) else { throw .wrongProfile }
        let state: AbiturBWState
        do {
            state = try JSONCoding.makeDecoder().decode(AbiturBWState.self, from: selection.state)
        } catch {
            throw .unreadable
        }
        guard state.stateVersion <= AbiturBWState.currentStateVersion else {
            throw .tooNew(state.stateVersion)
        }
        guard AbiturBWRules.supportedCohorts.contains(state.cohort) else {
            throw .unsupportedCohort(state.cohort)
        }
        return state
    }

    /// `selection` with `state` stored in it.
    public func storing(_ state: AbiturBWState, in selection: ProfileSelection) -> ProfileSelection {
        var selection = selection
        selection.state = Self.encode(state)
        return selection
    }

    private static func encode(_ state: AbiturBWState) -> Data {
        do {
            return try JSONCoding.makeCompactEncoder().encode(state)
        } catch {
            // Plain values only: encoding cannot fail.
            preconditionFailure("AbiturBWState failed to encode: \(error)")
        }
    }
}

public enum AbiturBWStateError: Error, Sendable, Equatable {
    case wrongProfile
    case unreadable
    case tooNew(Int)
    /// V-12: only cohorts this rule set has been checked for are enabled.
    case unsupportedCohort(Int)
}
