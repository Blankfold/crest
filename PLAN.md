# Crest — Plan

Status: planning done, no code yet. Written 2026-12-15 from an interview with the owner.
Label: Blankfold (small, polished, local-first apps). Sibling apps: Hush (macOS menu bar), Prune (iOS).

How to read this file:
- **D-xx** are decisions. Do not change one without asking.
- **R-xx** are Abitur rules. **[Verify]** marks a rule that is not settled by the sources we have; each one lists the default the code uses until it is confirmed (§6.4).
- **M0…M12** are milestones. Each fits one fresh Claude Code session and has its own "done when" and test plan (§11). Do not build ahead of the current milestone.

---

## 1. Product summary

**Crest** is a calm macOS menu bar app plus a main window for students. **Exams are the product; study time is the tool.**

- You enter your exams (Klausuren, tests, GFS, Abitur exams) per subject, with a date. The menu bar counts down to the next one: `Physik · 4d`.
- You start a study timer from the menu bar. It assigns itself to the subject of the next upcoming exam; you can change that.
- Each exam collects the study time before it. After the exam you enter the grade.
- Over time, Crest shows honestly whether more study time went along with better grades **for you**. No "AI insights", no scores, no streaks.
- Grades and averages come from a **grading profile**. The core knows nothing about any grading system. v1 ships one deep profile: **Abitur Baden-Württemberg (allgemein bildendes Gymnasium, Abitur 2028 rules)**, with half-year grades, the 40-course Block I selection, Block II and a projected Abitur grade.
- 100% local. No network, no accounts, no analytics.

Positioning line (draft): *"Know what's next. Study steadily. See what it did."*

---

## 2. Scope

### 2.1 v1 (must-have)
- Menu bar extra with countdown or running timer, popover with timer controls and next exams.
- Main window: Upcoming, Subjects, Study log, Insights, Abitur (profile report).
- Assessments with kind, date, optional time, weight, grade. Official half-year grades per course.
- Stopwatch timer with pause, auto-assignment, manual session add/edit/delete.
- Study time per exam (derived attribution, §5.6).
- Insights: study hours vs. result scatter with an honest, threshold-gated summary (§8).
- Grading-profile architecture (§5) with one shipped profile (Abitur BW 2028) and one test-only profile.
- Abitur BW: setup of courses, estimates, projection, automatic Block I selection, Block II, pass checks, final grade (§6, §7).
- Onboarding: language, profile setup, notifications opt-in, launch at login opt-out.
- English and German, chosen on first launch.
- Optional reminder the evening before an exam (local notification).
- JSON store with automatic backups, export and import.

### 2.2 Later (v1.1+), not now
- Manual pin/exclude of courses in the Block I selection (D-12).
- What-if tools ("what do I need in the oral exam to reach 2,0?").
- More profiles: other German states, Gemeinschaftsschule and Berufliches Gymnasium in BW, university/ECTS, percentages, GPA, international.
- Widgets, Shortcuts/App Intents, global hotkey for the timer.
- Developer ID signing and notarization (§10).

### 2.3 Explicit non-goals (now and probably forever)
- Network features of any kind: sync, iCloud, accounts, update checks, crash reporting, analytics, calendar or school-portal import.
- Gamification: streaks, badges, confetti, daily goals, guilt notifications.
- Pomodoro, break reminders, idle detection, app/website blocking.
- To-do lists, topic checklists, flashcards, notes.
- Course-choice validation (hours per week, Belegpflicht). The school does that; Crest only checks what the calculation needs (R-10).
- Latinum/Graecum/Hebraicum, Fachhochschulreife, repeat-year rules, printing or exporting a Zeugnis.
- iPhone/iPad companion.
- "AI" anything.

---

## 3. Decisions log

### Product
| ID | Decision | Status |
|---|---|---|
| D-01 | Name **Crest**, final (owner, 2026-12-19, renamed from Steady before any release); slug `crest`, repo `Blankfold/crest`, app `Crest.app`, project and scheme `Crest`. Kept from the old name, so existing data is found and formats don't change: bundle ID `app.blankfold.steady`, `Application Support/Steady`, `steady.json` and backup names, `.steady.json` exports, reminder identifiers. Also kept (internal): folders `Steady/`, targets `SteadyCore` and `SteadyTests`, type names, local checkout `~/Developer/blankfold/crest` (`steady` next to it is a link to it). Conflict check and trademark check (DPMA/EUIPO) for "Crest" are still open. | Decided |
| D-02 | Exams are the primary object; study sessions exist to serve them. | Decided |
| D-03 | Track all graded work (Klausur, Test, GFS, Abitur exams). The official half-year grade is entered when the Zeugnis arrives; before that the app shows an **estimate**: weighted mean of that course's graded assessments in that half-year. Default weights Klausur 1, Test 0.5, GFS 1, Other 1; editable per assessment. Shown with one decimal and "≈". | Decided |
| D-04 | Projection for unknown future values: each missing course grade = that subject's current average (official grades first, else estimates); overridable per course. Abitur exam defaults: written = average of that Leistungsfach's known courses; oral = average of that subject's known courses. Everything projected is visibly marked. Confirmed reading (owner, 2026-12-16): precedence official > estimate > override > subject average (an override never replaces a running estimate); the average is the mean over the subject's known courses, each its official grade if entered, else its estimate; a subject with no known course has no basis ("no basis yet", never 0) and is not filled from other subjects; projected values enter the Abitur calculation as whole points, rounded half up. | Decided |
| D-05 | Block I selection is automatic: Crest picks the best legal 40 courses and the two Leistungsfächer to double, and explains why each course is counted. Manual pin/exclude is v1.1. | Decided |
| D-06 | Timer: stopwatch with pause; manual add/edit of sessions; one timer at a time; the running time replaces the countdown in the menu bar. No Pomodoro, no idle detection. | Decided |
| D-07 | Insights: scatter of study hours vs. result; nothing but "not enough data yet" below 8 eligible exams; above that one plain sentence based on Spearman rank correlation, never a number that looks more precise than it is (§8). | Decided |
| D-08 | Languages: English (development language) and German. Chosen on the first onboarding screen, changeable in Settings (needs relaunch, see R-UI-1). Other profiles will bring other regions later. | Decided |
| D-09 | Price: free, like Hush. No StoreKit, no in-app purchases. | Decided |
| D-10 | v1 BW scope: allgemein bildendes Gymnasium (Normalform and Aufbauform, AGVO), rule set "Abitur 2028". Gemeinschaftsschule and Berufliches Gymnasium are separate future profiles. Later cohorts (and the G9 cohorts) get their own rule-set version after checking their Leitfaden. | Decided |
| D-11 | Source precedence for rules: current consolidated AGVO > Leitfaden Abitur 2028 (KM, 16.12.2025) > AGVO as published 2018 (GBl. 2018 Nr. 17). Conflicts are [Verify]. In-app note: "Unofficial calculation. Your school's result is binding." | Decided |
| D-12 | Cuts accepted by owner (§2.3). | Decided |

### Technical
| ID | Decision | Status |
|---|---|---|
| D-20 | Swift 6 language mode, strict concurrency `complete`, SwiftUI + Observation, macOS 14+, universal binary. XcodeGen (`project.yml`, `.xcodeproj` gitignored). Swift Testing. No third-party dependencies. Apple frameworks only (SwiftUI, Charts, UserNotifications, ServiceManagement, AppKit where needed). | Decided |
| D-21 | `SteadyCore` is a static library with all models, profiles, calculations, statistics and persistence. No SwiftUI/AppKit imports. The app target holds views, view models and system integrations (notifications, login item, menu bar). | Decided |
| D-22 | Official calculations use exact integer/rational arithmetic (`Rational` in Core). `Double` is allowed only for display estimates and statistics. Rounding is always an explicit, named function (e.g. `roundHalfUp`). | Decided |
| D-23 | Storage: one JSON document (`steady.json`) in Application Support, written atomically, plus a separate small `timer.json` for the running timer. Rolling backups (last 10 launches + one per week, max 20 files; a launch whose data is identical to the newest backup adds no copy, decided 2026-12-16). Export/Import of the whole document as `.steady.json`. No SwiftData, Core Data or CloudKit. Schema-versioned with explicit migrations. | Decided |
| D-24 | **App Sandbox on**, with no network entitlement, so the OS itself blocks network access. Only `com.apple.security.files.user-selected.read-write` (export/import). Hardened Runtime on. Must be confirmed in M0 to launch with an ad-hoc signature (risk K-4). | Decided, check in M0 |
| D-25 | App is a menu bar app (`LSUIElement = YES`) with a main `Window` scene. Dock icon only while the main window or the onboarding window is open (activation policy `.regular` while open, `.accessory` after it closes; onboarding added 2026-12-16, so it can't get lost). | Decided |
| D-26 | Distribution like Hush: ad-hoc signed universal DMG plus `.sha256`, GitHub Releases, linked from blankfold.app. "Check for Updates…" only opens the releases page in the browser. | Decided |
| D-27 | Grading profiles are self-contained modules (§5.4). A test-only profile in `SteadyTests` (German grades 1–6, lower is better) proves the core is grading-system-agnostic. | Decided |

### Design
| ID | Decision | Status |
|---|---|---|
| D-40 | Feel: dark-first, follows the system light/dark setting. "Quiet notebook calm + precise numbers": warm neutral surfaces, generous spacing, tabular (monospaced-digit) numerals, hairline separators. | Decided |
| D-41 | One accent: orange. Accent is a fill or stroke (timer dot, counted-course marker, primary button), never body text. Hush is mint #4FD1B5, Prune coral #F2766B. **Final values (M5, 2026-12-16):** dark and dark + Increase Contrast **#FF9A2D** (7.0–9.2:1 on their surfaces); light **#F58209** (only 2.3–2.6:1 on the light surfaces, below WCAG's 3:1 for graphics; accepted by the owner because the accent is never the only cue, D-43); light + Increase Contrast **#B34D00** (≥ 4.6:1). White on either orange fails contrast, so labels on an accent fill use the palette's `onAccent` (dark ink, white only on #B34D00). Values live in `SteadyCore/Design/Palette.swift` and the `AccentColor` asset; `PaletteTests` keeps both in sync and checks every rule. | Decided |
| D-42 | No celebration UI. Entering a grade is quiet: the value appears, the insight updates. Missing grades are marked in the app, never nagged about. | Decided |
| D-43 | States (projected, estimate, official, counted, not counted) use shape and typography, not extra hues: official = regular, estimate = "≈" + secondary color, projected = italic + dotted underline, not counted = in parentheses like the official Zeugnis "(07)". | Decided |
| D-44 | Menu bar label: `Physik · 4d`, `Physik · tomorrow`, `Physik · today`; while timing `● 0:42 Physik`; short mode (`4d`, `● 0:42`) is an option. No upcoming exam and no timer → icon only (§7.2). | Decided |
| D-45 | Notifications: off by default, offered in onboarding. One kind only: the evening before an exam (default 19:00, adjustable). No grade-entry reminders. | Decided |
| D-46 | Launch at login: shown in onboarding, **on by default** (opt-out). | Decided |

---

## 4. Technical architecture

### 4.1 Targets and folders

```
crest/
  project.yml
  PLAN.md, CLAUDE.md, README.md
  SteadyCore/                  # static lib, no UI
    Foundation/                # Rational, rounding, IDs, Clock protocol, Calendar helpers
    Model/                     # Workspace, Subject, Term, Enrollment, Assessment, TermResult, StudySession, RunningTimer
    Grading/                   # GradeScale, GradeValue, GradingProfile protocol, ProfileRegistry, QualificationReport
    Design/                    # colour palette per appearance and the WCAG contrast check (M5)
    Profiles/
      AbiturBW/                # everything Abitur-BW-specific (rules, catalog, optimizer, report)
    Study/                     # TimerMachine, Attribution, upcoming-exam selection, menu bar label formatting
    Insights/                  # eligibility, Spearman, summary sentence
    Persistence/               # Store (actor), migrations, backups, export/import
  Steady/                      # app
    App/                       # SteadyApp, AppModel, activation policy, language
    DesignSystem/              # tokens, typography, components
    MenuBar/                   # label, popover
    Features/                  # Onboarding, Upcoming, Subjects, StudyLog, Insights, Settings
    Profiles/AbiturBW/         # Abitur setup + report views (optional per profile)
    Services/                  # Notifications, LoginItem
    Resources/                 # Info.plist, entitlements, Assets, Localizable.xcstrings
  SteadyTests/
    Core/ …                    # per Core area
    Profiles/AbiturBW/         # rule tests, fixtures F1–F4
    Profiles/TestGrades16/     # test-only profile
  Scripts/                     # privacy-audit.sh, profile-guard.sh, make-icons.sh, release.sh
  Design/                      # AppIcon.svg, menu bar glyphs, DMG background
```

### 4.2 Concurrency
- `Store` is an `actor` that owns the document and does all file IO. The UI works on an `@MainActor @Observable AppModel` holding a snapshot (a value type, `Workspace`); edits go through intent methods that update the snapshot and ask the store to save (debounced, ~0.5 s, plus immediately on quit).
- All Core models are `Sendable` value types. Profiles are `Sendable` structs.
- Time comes through a `Clock`-like protocol (`now`, `calendar`, `timeZone`) so countdowns, attribution and the timer are testable.

### 4.3 Persistence details
- File: `~/Library/Containers/app.blankfold.steady/Data/Library/Application Support/Steady/steady.json` (sandboxed path).
- `schemaVersion` integer; migrations are pure functions `vN → vN+1`, tested with stored fixture files.
- Atomic write (`Data.write(options: .atomic)`); on decode failure, the file is moved aside (`steady.corrupt-<date>.json`) and the user is offered the latest backup. Never silently start empty.
- Backups in `Backups/`, rotated (D-23). Settings › Data: Export, Import (replace, with confirmation and an automatic backup first), Reveal backups in Finder, Erase all data (confirmation).
- Preferences (language, label mode, notification time, onboarding done) stay in `UserDefaults`, as in Hush.

---

## 5. Data model and the profile abstraction

### 5.1 Principles
1. The core stores **facts** (subjects, terms, enrollments, assessments, grades, sessions) in profile-neutral form. Anything a grading system interprets is a **key string** defined by the profile (course level `"lf"`, assessment kind `"klausur"`, subject tag `"naturwissenschaft"`).
2. Grades are stored as the profile's scale values, never converted. Conversion only happens for display and for Insights (normalized 0…1).
3. Profile-specific settings live in an opaque, profile-versioned blob that only the profile decodes.
4. Everything a profile computes is a **derived** value. Nothing derived is stored.

### 5.2 Core types (sketch, not final code)

```swift
struct Workspace: Codable, Sendable {
    var schemaVersion: Int
    var profile: ProfileSelection          // which profile + its private state
    var subjects: [Subject]
    var terms: [Term]                      // e.g. Kurshalbjahr 1–4
    var enrollments: [Enrollment]          // subject × term × level ("a course")
    var assessments: [Assessment]          // exams and other graded work
    var termResults: [TermResult]          // official term grade per course
    var sessions: [StudySession]
    var trackingStartedAt: Date            // first launch; used by Insights eligibility
}

struct ProfileSelection: Codable, Sendable {
    var profileID: String                  // "de.bw.gymnasium"
    var rulesetVersion: String             // "abitur-2028"
    var state: Data                        // JSON owned by the profile, with its own version
}

struct Subject: Codable, Sendable, Identifiable {
    var id: SubjectID
    var name: String                       // user-facing, e.g. "Physik"
    var shortName: String?                 // for the menu bar, e.g. "Phys"
    var catalogKey: String?                // profile catalog entry, e.g. "physik"
    var isArchived: Bool
}

struct Term: Codable, Sendable, Identifiable {
    var id: TermID
    var index: Int                         // order within the profile's term template
    var name: String
    var start: Date?, end: Date?
}

struct Enrollment: Codable, Sendable, Hashable {   // a "Kurs"
    var subjectID: SubjectID
    var termID: TermID
    var levelKey: String                   // profile-defined, e.g. "lf", "basis", "wahl"
}

struct Assessment: Codable, Sendable, Identifiable {
    var id: AssessmentID
    var subjectID: SubjectID
    var termID: TermID?                    // derived from date if nil
    var kindKey: String                    // profile-defined, e.g. "klausur", "abi.written"
    var title: String?
    var date: Date                         // day of the exam
    var time: DateComponents?              // optional start time
    var weight: Rational?                  // nil = kind default
    var grade: GradeValue?                 // nil until entered
    var isStudyTarget: Bool                // timer may auto-assign to it (default from kind)
    var excludedFromInsights: Bool         // "I studied for this outside Steady"
    var isCancelled: Bool
}

struct TermResult: Codable, Sendable {     // official Halbjahresleistung
    var subjectID: SubjectID
    var termID: TermID
    var grade: GradeValue
}

struct StudySession: Codable, Sendable, Identifiable {
    var id: SessionID
    var subjectID: SubjectID
    var pinnedAssessmentID: AssessmentID?  // only when the user pinned it explicitly
    var intervals: [DateInterval]          // pauses are gaps between intervals
    var source: Source                     // .timer, .manual
    var note: String?
}

struct RunningTimer: Codable, Sendable {   // stored in timer.json
    var subjectID: SubjectID
    var pinnedAssessmentID: AssessmentID?
    var intervals: [DateInterval]          // closed intervals
    var runningSince: Date?                // nil = paused
    var lastHeartbeat: Date                // written once a minute while running
}
```

### 5.3 Grade scales

```swift
struct GradeScale: Sendable, Hashable {
    let id: String                         // "de.points.0-15"
    let values: [GradeValue]               // ordered worst → best (or a numeric range + step)
    let direction: Direction               // .higherIsBetter / .lowerIsBetter
    func normalized(_ v: GradeValue) -> Double     // 0 = worst, 1 = best; Insights only
    func format(_ v: GradeValue, style: Style, locale: Locale) -> String
    func isValid(_ v: GradeValue) -> Bool
}
enum GradeValue: Codable, Sendable, Hashable {
    case integer(Int)                      // 0–15 points, 1–6 grades
    case rational(Rational)                // 1,3 / 87,5 % / GPA 3,7
    case symbol(String)                    // ECTS "A"…"F", ordered by the scale
}
```

Estimates are always `Rational` (or `Double` for display) and are typed as `GradeEstimate`, so they can't be mistaken for an official `GradeValue`.

### 5.4 The profile protocol

```swift
protocol GradingProfile: Sendable {
    var descriptor: ProfileDescriptor { get }      // id, rulesetVersion, localized name, region
    var scale: GradeScale { get }
    var termTemplate: TermTemplate { get }         // number + names of terms ("Kurshalbjahr 1…4")
    var courseLevels: [CourseLevel] { get }        // key + names ("lf" Leistungsfach …)
    var assessmentKinds: [AssessmentKind] { get }  // key, names, default weight, isStudyTarget, isFinalExam
    var subjectCatalog: [SubjectTemplate] { get }  // key, names, tags
    func defaultState() -> Data
    func termEstimate(_ input: TermEstimateInput) -> GradeEstimate?   // default: weighted mean
    func setupIssues(_ ws: Workspace) -> [SetupIssue]                 // errors/warnings for the setup
    func qualification(_ ws: Workspace, projection: ProjectionPolicy) -> QualificationReport?
}

struct QualificationReport: Sendable {             // generic, rendered by a generic view
    var headline: ReportValue                       // e.g. "Ø 2,5"
    var sections: [ReportSection]                   // Block I, Block II, …
    var checks: [PassCheck]                         // status + localized explanation + rule refs
    var provenance: Provenance                      // .official / .containsEstimates / .containsProjections
}
```

**Adding a profile is a self-contained change:**
1. `SteadyCore/Profiles/<Name>/`: the profile struct, its state type, catalog, rules.
2. `SteadyTests/Profiles/<Name>/`: rule tests and fixtures.
3. Optional `Steady/Profiles/<Name>/`: custom setup and report views (`ProfileUI` protocol). Without them the generic setup and generic report views are used.
4. One line each in `ProfileRegistry` (Core) and `ProfileUIRegistry` (app).
5. Strings in `Localizable.xcstrings`.

`Scripts/profile-guard.sh` fails if profile-specific identifiers (e.g. `AbiturBW`, `Leistungsfach`, catalog keys) appear outside their profile folders and the two registries. The test-only profile `TestGrades16` (grades 1–6, lower is better, simple mean, no qualification) runs the generic flows: estimates, Insights normalization, report rendering.

### 5.5 Abitur BW profile state

```swift
struct AbiturBWState: Codable, Sendable {
    var stateVersion: Int
    var cohort: Int                         // 2028
    var oralSubjects: [SubjectID]           // 0–2 while undecided
    var besondereLernleistung: BLL?         // components + chosen/auto placement
    var projectionOverrides: [CourseKey: Int]   // user-assumed points for future courses
    var examAssumptions: [SubjectID: ExamAssumption]  // assumed exam points for projection
}
```
Abitur exam parts are ordinary assessments with kinds `abi.written`, `abi.kommunikation`, `abi.practical`, `abi.oral`, `abi.oral.additional`, `abi.oral.practical`. Catalog tags per subject: `af1|af2|af3|none`, `pflicht|wahl`, `fremdsprache` (ab Klasse 8), `fremdsprache-spaet` (late-starting, V-13), `naturwissenschaft`, `nwt-informatik`, `kunst-musik`, `deutsch`, `mathematik`, `geschichte`, `geo-gk`, `sport`, `lut`, `wirtschaft`, `max2courses` (DG, Astronomie, Geologie, Philosophie, Psychologie…).

### 5.6 Study attribution (derived, not stored)
- A session belongs to its `pinnedAssessmentID` if set. Otherwise it belongs to the **first** non-cancelled study-target assessment of the **same subject** whose exam moment is at or after the session's end. Exam moment = date + time, or the end of that day if there's no time.
- Sessions after a subject's last known exam stay unattributed until a later exam is added; then they attach automatically.
- "Study time before exam X" = sum of the durations of the sessions attributed to X.
- Because nothing is stored, moving or deleting an exam re-attributes correctly.

### 5.7 Timer auto-assignment
- On start: the subject of the next upcoming assessment (earliest exam moment ≥ now, `isStudyTarget`, not cancelled, no grade yet). Same moment → earliest created. None → the last used subject. None at all → the popover asks.
- While running, the subject can change; the whole running session moves with it.

---

## 6. Abitur Baden-Württemberg rules (rule set "abitur-2028")

### 6.1 Sources
- **[LF28]** Kultusministerium BW, *Leitfaden für die gymnasiale Oberstufe, Abitur 2028* (16.12.2025), §1 (allgemein bildende Gymnasien). Pages cited as LF28 p.N. Public PDF on km.baden-wuerttemberg.de. Not committed to the repo.
- **[AGVO18]** *Abiturverordnung Gymnasien der Normalform (AGVO)*, Artikel 1 of the Verordnung of 19 Oct 2018, GBl. 2018 Nr. 17, pp. 389 ff. This is the original text of the current system; it has been amended since (LF28 differs in places).
- The consolidated current AGVO (landesrecht-bw.de) could not be loaded on 2026-12-15 (portal error). Checking it is the first step for every [Verify].

### 6.2 Scale and terms
- **R-01** Points 0–15. Mapping (LF28 p.8, AGVO18 §6): 15/14/13 = sehr gut (1+/1/1−), 12/11/10 = gut, 9/8/7 = befriedigend, 6/5/4 = ausreichend, 3/2/1 = mangelhaft, 0 = ungenügend. Only whole points are official grades.
- **R-02** A course is "unterpunktet" below 5 points (LF28 p.8).
- **R-03** Kursstufe = four Kurshalbjahre (Hj 1–4). A *course* = one subject in one half-year (LF28 p.5, p.48). Course levels: Leistungsfach (5 h), Basisfach (3 h or 2 h), Wahlbereich.
- **R-04** Three Leistungsfächer, four courses each. Two of the three must be Deutsch, Mathematik, a foreign language (ab Kl. 8) or a natural science (LF28 p.7). Setup *warning* only.
- **R-05** Minimum Klausuren (LF28 p.8): LF 2/2/2/1 per Hj (Sport LF differs); Basisfach 1 per Hj except Sport. Informational only; not enforced.

### 6.3 Gesamtqualifikation

**Block I (courses), max 600 points**
- **R-06** Exactly **40 courses** are counted (LF28 p.12–13, AGVO18 §17(1)). The counted set must contain:
  1. all **12 Leistungsfach courses**;
  2. unless already Leistungsfach: **Deutsch 4**, **Mathematik 4**, **at least 4 in one foreign language** (begun by Kl. 8 at the latest), **at least 4 in one natural science**, **Geschichte 4**, the **compulsory Geographie and Gemeinschaftskunde courses**, **2 courses in Bildende Kunst or Musik**;
  3. the courses of the **oral exam subjects**, if not already included;
  4. **either** 4 courses in each of two foreign languages **or** 4 in each of two natural sciences, or one natural science plus Informatik or NwT (LF28 p.13 footnote) — see V-10, V-15;
  5. the rest freely chosen.
- **R-07** Bildende Kunst/Musik: any two courses of the one subject taken. AGVO18 §17(1) 2e says only "zwei Kurse in einem der Fächer". The optimizer picks the best two.
- **R-08** Geographie/Gemeinschaftskunde: normally GK in Hj 1 and 4 and Geo in Hj 2 and 3 (AGVO18 §10(4)), unless the school deviates. With Leistungsfach Wirtschaft only the first GK course and one Geo course are compulsory (LF28 p.7, p.16). If Geo or GK is itself a Leistungsfach, the other subject's compulsory courses are counted (see V-09). Crest takes the actual half-years from the user's enrollments.
- **R-09** Two of the three Leistungsfächer are **doubled** (LF28 p.12). So the sum runs over S = 48 weighted course results.
- **R-10** E_I = **(P / S) × 40**, rounded to whole points "in üblicher Weise" (AGVO18 Anlage 1; LF28 p.12 gives P × 40 / 48). P = sum of points of counted courses, doubled courses twice. Code: `E_I = roundHalfUp(40·P, S)` with integers. → V-01.
- **R-11** Besondere Lernleistung (BLL) in Block I: counts as **two courses**, its Gesamtnote in double weighting (max 30 points) (LF28 p.13, AGVO18 §17(1)). Seminarkurs Gesamtnote = ½ the two half-year courses + ¼ Kolloquium + ¼ Dokumentation (LF28 p.16, AGVO18 §15(3)). → V-11.
- **R-12** Block I pass conditions (LF28 p.20, AGVO18 §17(1), §28(1)):
  - E_I ≥ 200;
  - at most **8** counted courses below 5 points **in single weighting** (a doubled course counts once), of which at most **3** in Leistungsfächern (settled by AGVO18 §17(1) "in einfacher Wertung");
  - no course with 0 points → V-06, V-16.
  - A BLL in Block I below 5 (or with 0) points counts as two such courses → V-14.

**Block II (Abitur exam), max 300 points**
- **R-13** Five exam subjects: the three Leistungsfächer written, two oral (LF28 p.9). Oral subjects come from the Basisfächer of the Pflichtbereich or VK Mathematik, VK Sprache, Informatik, Literatur und Theater, late-starting foreign language. Deutsch and Mathematik must be exam subjects; all three Aufgabenfelder must be covered; GK/Geo as oral subject only with all four half-years; the 40-course limit must not be exceeded by the choice (LF28 p.9, AGVO18 §21(2)). Setup check (error if violated).
- **R-14** Points per exam subject, ×4 weighting (LF28 p.13–14, AGVO18 §17(2), Anlage 2):
  - only written or only oral: 4 × result; an oral subject with an additional oral exam → V-17;
  - written + (additional) oral: PF = (2s + m) / 3, **not rounded**; 4 × PF is rounded to whole points (".5 rounds up", LF28 p.14). Code: `roundHalfUp(4·(2s+m), 3)`. Examples: s=10, m=11 → 41.33 → **41**; 4·32/3 = 42.67 → **43**. All 256 cells of the Anlage 2 table are a test.
- **R-15** Modern foreign languages: written result s = written part ×3 + Kommunikationsprüfung ×1, divided by 4 (LF28 p.9). → V-02, V-03.
- **R-16** Bildende Kunst, Musik, Sport as written subject: written and practical parts weighted equally (LF28 p.9, AGVO18 §24(1)). → V-04.
- **R-17** Sport or Literatur und Theater as **oral** subject: oral part ×1, practical part ×2 (AGVO18 §26(7); not in LF28). → V-05.
- **R-18** BLL in Block II: replaces one oral subject that is not Deutsch or Mathematik, weighted ×4, only if all three Aufgabenfelder stay covered (LF28 p.9, p.16; AGVO18 §17(2)). → V-08.
- **R-19** Block II pass conditions (LF28 p.20, AGVO18 §27(2)): sum ≥ 100; in three exam subjects, two of them written (= Leistungsfächer), at least 20 points each; in every exam subject at least 4 points (all ×4). Consequences shown in the explanation: 0 in a written exam needs ≥ 3 in an additional oral exam; an oral subject needs ≥ 1 (0 → Zusatzprüfung with ≥ 2).
- **R-20** No compensation between blocks (LF28 p.20).

**Total**
- **R-21** Gesamtpunktzahl = E_I + E_II (300–900). Durchschnittsnote from the official table (LF28 p.13, AGVO18 Anlage 3): 900–823 → 1,0; then steps of 18 points per 0.1 (822–805 → 1,1 … 318–301 → 3,9); 300 → 4,0. The table is the source of truth (stored as data). Cross-check test: for 300 ≤ E ≤ 822, grade = ⌊(17/3 − E/180) × 10⌋ / 10.
- **R-22** Deadlines (LF28 p.15), informational: the two doubled Leistungsfächer, the extra counted courses and BLL placement are decided by the student one school day after the Hj-4 Zeugnis. Crest's optimizer makes the best such choice for the projection and shows it as a suggestion.

### 6.4 [Verify] list (with the defaults the code uses)

| ID | Question | Default until confirmed |
|---|---|---|
| V-01 | Block I rounding of exactly .5 (happens when P ≡ 3 mod 6). "In üblicher Weise" is not defined. | Round half up. |
| V-02 | Foreign-language written result: LF28 says written ×3 + Kommunikation ×1; AGVO18 §24(2) says ×2 + ×1. Amended? | 3 : 1 (newer source). Weighting is a rule-set parameter. |
| V-03 | Is the foreign-language combined result rounded to whole points before ×4 or before (2s+m)/3? | Not rounded (exact rational). Note: written-only then gives exactly 3w + k. |
| V-04 | Same question for the written + practical result in BK/Musik/Sport. | Not rounded. Written-only gives exactly 2(w + p). |
| V-05 | Sport/LuT oral exam oral ×1 + practical ×2 still in force? Rounding? | In force; not rounded before ×4, then round half up. |
| V-06 | "No course with 0 points": AGVO18 §17(1) says among counted courses; LF28 p.20 says among compulsory (belegpflichtige) courses. | Check both; either fails the pass check. The explanation cites both. |
| V-07 | Limits on counting Sport, Ethik/Religion, Wahlbereich courses (VK, LuT, DG) in Block I? None found. DG etc. can only be taken as two courses (AGVO18 §13(3)). | No counting limit; a `max2courses` subject has at most 2 courses. |
| V-08 | When a BLL replaces an oral subject, is it one of the "five exam subjects" for the ≥ 20 and ≥ 4 checks? | Yes, it takes the oral subject's place. |
| V-09 | If Geo or GK is a Leistungsfach (e.g. LF GK, Geo in Hj 1 and 2), which GK courses are compulsory and must be counted? | All GK Basisfach courses the user is enrolled in are compulsory-counted. Ask the Oberstufenberater. |
| V-10 | NwT/Informatik as the "second science" for the two-sciences rule: in LF28, not in AGVO18 (NwT added later). | Allowed (LF28). |
| V-11 | Rounding of the BLL Gesamtnote (½ + ¼ + ¼). | Round half up to whole points. |
| V-12 | Do the rules stay the same for Abitur 2029+ (still G8)? | Rule set is labelled "abitur-2028"; later cohorts need a check against their Leitfaden before being enabled. |
| V-13 | Subject catalog and tags (not in §6): which subjects exist, each subject's Aufgabenfeld and Pflicht-/Wahlbereich, and how a late-starting language differs from one begun by Kl. 8. Used by R-06, R-13. | Owner-confirmed table (2026-12-16) in `AbiturBWRules.subjectCatalog`: **af1** Deutsch, Englisch, Französisch, Latein, Griechisch, Spanisch, Italienisch, Russisch (`fremdsprache`), Bildende Kunst, Musik (Pflicht); VK Sprache, LuT, late-starting Spanisch/Italienisch/Russisch as separate entries with `fremdsprache-spaet` instead of `fremdsprache` (Wahl). **af2** Geschichte, Geographie, Gemeinschaftskunde, Wirtschaft, Religion ev./kath., Ethik (Pflicht); Philosophie, Psychologie (Wahl). **af3** Mathematik, Physik, Chemie, Biologie (`naturwissenschaft`), NwT, Informatik (Pflicht); VK Mathematik, DG, Astronomie, Geologie (Wahl). **none** Sport (Pflicht), Seminarkurs (Wahl). |
| V-14 | A BLL counted in Block I with a Gesamtnote below 5 (or 0): does it count toward R-12's "max 8 below 5" and the 0-point check, and as how many courses? Not in §6. | Counts as **two** courses (R-11 "counts as two courses"): a BLL below 5 adds 2 to the count, a 0-point BLL fails the 0-point check. Owner default, 2026-12-16. |
| V-15 | R-06.4 "two foreign languages": may one of them be a late-starting language (`fremdsprache-spaet`)? Not in §6. | **No**, only languages begun by Kl. 8 at the latest (conservative: never builds a set that might be illegal). Owner default, 2026-12-16. |
| V-16 | V-06's "compulsory (belegpflichtige) courses": Crest doesn't know the exact Belegpflicht. | Every course of a Pflichtbereich subject (catalog tag `pflicht`), at any level, counted or not. Errs toward failing. Owner default, 2026-12-16. |
| V-17 | An **oral** exam subject with an additional oral exam (Zusatzprüfung): R-14 gives no formula. | Mean of both, not rounded, then ×4 rounded half up: 4 × (m + z) / 2. Matches R-19's "0 → Zusatzprüfung with ≥ 2". For Sport/LuT the combined oral result (R-17) is averaged with z. Owner default, 2026-12-16. |

Each V-item is a single named constant or function in `Profiles/AbiturBW/Rules.swift` with a doc comment pointing here, so a correction is one change plus its test.

### 6.5 Block I optimizer
- Inputs: the value of every enrolled course (official > estimate > projected), its subject tags, the oral subjects, the BLL.
- Enumerate the small decision space: which 2 of 3 Leistungsfächer to double (3), which foreign-language/science pair satisfies R-06.4 (≤ 4), BLL in Block I, in Block II or not counted (≤ 3), plus the best 2 of 4 Kunst/Musik courses.
- For each option: mandatory set M (error if |M| > 40), then fill 40 − |M| slots with the highest remaining courses (ties: prefer a course ≥ 5 points, then the earlier half-year, so results are deterministic).
- Pick the option with the highest total E_I + E_II that passes all checks. If none passes, the highest total, with the failing checks shown.
- Correctness net: a brute-force test over random small inputs compares with exhaustive subset search (F4).

### 6.6 Test fixtures
- **F1, Zeugnis Muster (LF28 p.52).** LF Deutsch (11,9,11,10)*, Physik (13,11,11,12)*, Sport (10,9,9,10); Englisch 8,9,9,8; Musik 8,9,(7),(7); Geschichte 11,9,10,12; GK 9,–,–,5; Geo –,8,6,–; Religion 9,9,10,10; Mathe 7,6,5,6; Bio 9,10,7,9; LuT 10,10,(9),(9). Exams: Deutsch s 10 + m 11, Physik 11, Sport 10, Mathe oral 7, Geschichte oral 10. **Expected: P = 452, E_I = 377, E_II = 41+44+40+28+40 = 193, total 570, grade 2,5; Deutsch and Physik doubled; Musik Hj3/4 not counted.** Note: Religion 9,9 and LuT 9,9 tie for the last two slots; the test asserts the totals and the forced exclusions, not the tie.
- **F2, invented profile (Abitur 2028).** LF Deutsch, Chemie, Gemeinschaftskunde. Basis: Mathematik, Französisch, Informatik, Geschichte, Geographie (Hj 1, 2), Religion (ev.), Sport, Musik. Wahl: Astronomie (2 courses). Oral subjects: Mathematik + Französisch (planned). Hj-1 Klausuren so far: Deutsch 13, GK 8, Chemie 10. Mandatory set = 12 + M4 + F4 + Inf4 + G4 + Geo2 + Musik2 = **32**; 8 free from Religion, Sport, Musik Hj 3/4, Astronomie. Used for projection and UI tests.
- **F3, edge cases:** P = 453 (E_I = 377.5 → 378, V-01); nine counted courses below 5; four LF courses below 5; a 0-point course counted vs. not counted (V-06); Block II = 99; only two subjects ≥ 20; written 0 with additional oral 3; foreign-language exam with Kommunikationsprüfung (3w+k) with and without an additional oral; BLL in Block I and in Block II; Wirtschaft LF; oral subject choice that pushes past 40 courses (setup error).
- **F4, property tests:** optimizer vs. brute force; the Anlage 2 table; the Anlage 3 table vs. the formula.

---

## 7. Screens and menu bar

### 7.1 Onboarding (first launch, a dedicated window)
1. **Language:** English / Deutsch (preselected from the system). Changing it relaunches before the next step.
2. **Profile:** "Abitur Baden-Württemberg (Gymnasium, from Abitur 2028)". A line says more profiles come later.
3. **Abitur setup:** Abitur year; half-year dates (prefilled with typical BW school-year halves, editable); three Leistungsfächer; Basisfächer with their half-years (GK/Geo pattern selectable); Wahlbereich subjects; planned oral subjects (optional); BLL (optional). Setup issues shown inline (R-04 warning, R-13 errors).
4. **Your next exams (optional):** quick add of subject + kind + date rows.
5. **Notifications:** toggle (off), with the time (19:00) and one sentence on what you'll get.
6. **Launch at login:** toggle (on).
Everything is changeable later in Settings.

### 7.2 Menu bar
- **Label priority:** running or paused timer → next exam → icon only.
  - Timer: `● 0:42 Physik` (h:mm, updated once a minute; paused `❚❚ 0:42 Physik`). Short mode `● 0:42`.
  - Exam: days = calendar days between today and the exam day (not 24-hour blocks). `Physik · today`, `Physik · tomorrow`, `Physik · 4d`; German `heute`, `morgen`, `4 T`. Short mode drops the subject. Uses `shortName` when set; names longer than ~12 characters are truncated.
  - An exam with a time drops off after that time; without a time, at the end of the day.
  - Recompute on minute tick (timer only), day change (`NSCalendarDayChanged`), wake, time zone change, and data edits.
- **Popover:** a left and a right click on the menu bar item open the same one. So the item is our own `NSStatusItem` with an `NSPopover`, not `MenuBarExtra` (owner, 2026-12-16).
  - Timer block: big start/stop, pause, the auto-picked subject with a menu to change it, today's study total.
  - Next three exams with countdown and study time collected so far.
  - "Enter grade" rows for past exams without a grade (inline points picker).
  - Footer: Open Crest, Settings…, Quit.
- **Timer edge cases:** after sleep or quit with a gap > 30 minutes (last heartbeat), on the next interaction: "Were you studying while your Mac was asleep?" → Keep / End at <time>. A session over 6 hours asks the same when stopped. Sessions shorter than 1 minute are not saved (a short note says so). The running timer survives quit and crash (`timer.json`).

### 7.3 Main window (`NavigationSplitView`)
- **Upcoming:** future exams grouped by week; each row shows subject, kind, date, countdown and study time so far. Past exams without a grade at the top in a quiet "Needs a grade" group. Toolbar: Add exam, Start timer.
- **Exam detail:** fields; grade entry; attributed sessions with total; "Exclude from Insights".
- **Subjects:** per subject the half-year grid (official / ≈ estimate / projected), its assessments, study time totals per half-year.
- **Study log:** sessions by day; add, edit (intervals, subject, pin to exam), delete with undo.
- **Insights:** §8.
- **Abitur:** a Zeugnis-like grid (subjects × Hj 1–4) with counted markers (accent dot) and uncounted values in parentheses; doubled Leistungsfächer marked "×2"; Block I, Block II, total, Durchschnittsnote; pass checks with plain-language explanations and rule IDs; a "How this is calculated" disclosure; a provenance banner ("Includes 21 projected values"); projection overrides editable inline; the note from D-11.
- **Settings (Settings scene):** General (language, launch at login), Menu bar (label mode), Notifications (on/off, time), Profile (edit setup), Data (export, import, backups, reveal, erase), About (version, Check for Updates… opens the releases page).

### 7.4 Localization and accessibility
- **R-UI-1:** the in-app language choice sets the app's `AppleLanguages` default and relaunches. [Verify in M6 that String Catalog lookup and formatters follow it on macOS 14 and 26.]
- **R-UI-2:** anything that expands (a disclosure) opens and closes by clicking its text as well as its triangle. macOS only reacts to the triangle by itself, so use `DisclosureRow` (`DesignSystem/Components.swift`), never a bare `DisclosureGroup`. (Owner, 2026-12-18; asked twice.)
- All strings in `Localizable.xcstrings` (en + de). Numbers via formatters (German decimal comma in "≈ 9,4").
- VoiceOver labels for the menu bar label, grid cells (value + state), the chart (audio-graph summary or a table alternative). Keyboard: ⌘N new exam, ⌘T start/stop timer, ⌘, Settings.

---

## 8. Insights: honest and simple

- **Eligible exam:** has a grade, is a study target, not excluded, not cancelled, and its attribution window started at or after `trackingStartedAt` (window start = the previous exam in the same subject, or `trackingStartedAt` for the first one). Exams in the first 14 days of tracking are not eligible (partial data).
- **Chart:** scatter, x = study hours, y = result. A single subject → the profile's scale. All subjects → normalized 0–100 % with a note that subjects aren't directly comparable. Subject filter.
- **Below 8 eligible exams:** "Not enough data yet (5 of 8 exams)". No line, no number.
- **From 8 exams:** Spearman rank correlation ρ (ties by average ranks), shown only as words:
  - |ρ| < 0.2 → "No clear link between study time and results so far."
  - 0.2 ≤ |ρ| < 0.4 → "A weak tendency: more study time went along with better (or worse) results."
  - |ρ| ≥ 0.4 → "A clear tendency: …"
  - Always followed by "(n = 12)".
- Plus one simple comparison: median study hours split → mean result of the exams above vs. at/below the median, with both counts.
- Fixed footnote: "This shows what happened together, not what caused it. One more exam can change it."
- No p-values, no regression line, no predictions, no "you should study X hours".

---

## 9. Privacy guarantees and how they are checked

Guarantees (for the website's privacy lists):
- Stays on the Mac: subjects, courses, exams, grades, study sessions, settings, backups.
- Leaves the Mac: nothing. (Exports go only where the user saves them.)

Verification:
1. **Sandbox without a network entitlement** (D-24): the OS blocks sockets.
2. `Scripts/privacy-audit.sh` (from M0, before every commit): fails on `URLSession`, `URLRequest`, `import Network`, `NWConnection`, `WKWebView`, `SFSafari`, `CFNetwork`, sockets, `http://`/`https://` literals other than the allowlisted releases URL; fails if the entitlements contain `network`; with `--binary`, greps the built app for the same symbols.
3. No analytics, crash reporters, logging of grades or names (`Logger` messages carry no user data).
4. Release check: run the release build with Little Snitch/LuLu or `nettop` for a session and record "no connections" in the release notes.

---

## 10. Distribution

**Now (no Apple Developer account), same as Hush:**
- `Scripts/release.sh`: clean universal Release build, ad-hoc signature with Hardened Runtime and the sandbox entitlements, stripped, check for local paths, styled DMG, `.sha256`.
- GitHub Releases on the `Blankfold/crest` repo, linked from blankfold.app (`website/apps.config.ts` entry, a separate task in the website repo).
- README: install, SHA-256 check, "Open Anyway" steps, build from source (copy Hush's structure).
- Login item (`SMAppService.mainApp`) works ad-hoc, as in Hush. Local notifications with an ad-hoc signature: [Verify in M10] (risk K-5).

**What changes with an Apple Developer account:**
1. Sign Release with **Developer ID Application** (`DEVELOPMENT_TEAM`, `CODE_SIGN_IDENTITY`), **notarize** with `notarytool` and **staple** app and DMG. Gatekeeper opens it without the "Open Anyway" steps; the README and the website download note shrink.
2. Because the app is already sandboxed with no network, a **Mac App Store** build becomes a small step: App Store Connect record, privacy label "Data Not Collected", review. Optional; decide then.
3. Notifications and login items get a stable team identity (fewer re-prompts after updates).
4. Still no auto-updater (Sparkle would need the network). "Check for Updates…" keeps opening the releases page.

---

## 11. Milestones

Rules for every milestone: start by reading this file's relevant sections and CLAUDE.md. Finish with `xcodegen generate`, build, all tests green, no new warnings, `Scripts/privacy-audit.sh` and (from M2) `Scripts/profile-guard.sh` passing. Update this file's "As built" note for the milestone. Commit only when the owner asks.

Each milestone names the model and reasoning effort to start its session with (set them in the app's model picker or with `/model` and `/effort`). Opus 5.5 is for architecture, correctness-critical rules and design; Sonnet 5.5 for well-specified implementation work. Raise the effort if a session struggles; don't lower it for M3.

### M0: Skeleton and guardrails
- **Model / effort:** Sonnet 5.5, medium. Boilerplate modeled on Hush; little judgment needed.
- `project.yml` (targets SteadyCore, Steady, SteadyTests; Swift 6, strict concurrency, macOS 14, universal, ad-hoc signing; sandbox + user-selected files entitlement; `LSUIElement`), `.gitignore`, README skeleton, CLAUDE.md commands filled in.
- App: `MenuBarExtra` (`.window`) with a placeholder label and a `Window` scene; activation policy switching (D-25).
- `Scripts/privacy-audit.sh`, `Scripts/profile-guard.sh` (empty allowlist for now).
- **Done when:** builds and runs; menu bar item appears; opening the main window shows a Dock icon, closing it removes the icon; a Release ad-hoc build with the sandbox launches from /Applications after "Open Anyway" (K-4); both scripts pass and fail on planted violations.
- **Tests:** one trivial Swift Testing test in SteadyTests; script self-tests (temp file with `URLSession` → audit fails).
- **As built (2026-12-15):**
  - `project.yml` as planned (Swift 6, strict concurrency, macOS 14, universal, ad-hoc signing, sandbox + user-selected files only, Hardened Runtime, `LSUIElement`). Placeholder `SteadyCoreInfo` in Core; `SteadyApp` has `MenuBarExtra(.window)` and `Window("Steady", id: "main")`. `ActivationPolicy` switches `.regular`/`.accessory` from the window's `onAppear`/`onDisappear` (D-25). Minimal `Localizable.xcstrings` (en + de).
  - `Scripts/privacy-audit.sh` (`--root`, `--binary`), `Scripts/profile-guard.sh` (`--root`; forbidden-terms list, empty path allowlist until M2), `Scripts/test-scripts.sh` (plants violations; 11 checks).
  - Verified: Debug build and test green (1 test); Release universal build (x86_64 + arm64) is ad-hoc signed with Hardened Runtime and launches sandboxed (container `app.blankfold.steady` created, no network entitlement). K-4: launch OK locally. Manual check by the owner (2026-12-16): the quarantined Release build in /Applications is blocked by Gatekeeper, opens after "Open Anyway" (quarantine flag shows user approval), runs sandboxed with its container; the Dock icon appears only while the main window is open (D-25). Note: a locally built or copied app has no quarantine flag, so testing the Gatekeeper path needs `xattr -w com.apple.quarantine …` first.
  - Note for M12: Xcode adds `com.apple.security.get-task-allow` to the Release ad-hoc build; `release.sh` must re-sign without it.
  - Profile guard scans only `.swift` files, so localized strings in the catalog may name profile terms.

### M1: Core foundation and models
- **Model / effort:** Sonnet 5.5, high. Small surface, but exact arithmetic and calendar edge cases must be right.
- `Rational` (normalized, overflow-checked), `roundHalfUp(n, d)`, IDs, `Clock` protocol, calendar-day difference helper. All §5.2 model types, `GradeScale`, `GradeValue`, `GradeEstimate`.
- **Done when:** models encode/decode round-trip; arithmetic helpers are exact.
- **Tests:** Rational arithmetic and comparisons; `roundHalfUp` incl. .5 cases and negatives rejected; calendar days across DST changes and time zones; JSON round-trip of a full Workspace.
- **As built (2026-12-15):**
  - `Foundation/`: `Rational` (Int-based, always lowest terms with positive denominator; `adding/subtracting/multiplied/divided` return `nil` on overflow or ÷0, the `+ - * /` operators trap; comparison uses 128-bit products so it cannot overflow; JSON `{"n":1,"d":2}`, decoding rejects `d <= 0`). `roundHalfUp(_:_:) throws(RoundingError)` rejects `n < 0` and `d <= 0`; `Rational.roundedHalfUp()`. `Identifier<Tag>` with `SubjectID/TermID/AssessmentID/SessionID` (bare UUID string in JSON). `Clock` (`now`, `calendar`; `timeZone` is derived from the calendar) and `SystemClock`; `Calendar.calendarDays(from:to:)` and `Clock.calendarDays(until:)`. `JSONCoding` is the one encoder/decoder configuration (sorted keys, pretty-printed, ISO-8601 UTC dates with milliseconds; M2's `Store` reuses it).
  - `Model/`: every §5.2 type with public initializers; `Workspace.currentSchemaVersion = 1`; `StudySession.duration`. No validation or behavior yet (M2+, M8).
  - `Grading/`: `GradeValue` (hand-written stable JSON: `{"type":"integer","value":5}`), `GradeScale` (domain = integer range, rational range with step, or ordered symbols; `values` worst → best; `isValid`; `normalized` → `Double?`; `format(_:locale:)`; throwing initializer), `GradeEstimate` (wraps a `Rational`, deliberately not `Codable`).
  - Removed the M0 placeholder `SteadyCoreInfo` and its smoke test. 59 tests in 6 suites. Test support: `FixedClock`, `SeededGenerator`, `Calendar.gregorian(_:)`.
  - Deviations from the §5.3 sketch (confirmed 2026-12-16, see M2): `GradeScale.format` has no `style` parameter (the `Style` type is not defined anywhere; add it when a profile needs one); `Clock.timeZone` is derived, not a separate requirement; `ProfileSelection.state` encodes as base64 (M2 may want embedded JSON for readable exports).
  - No [Verify] item is implemented here. V-01, V-03, V-04, V-05 and V-11 will use `roundHalfUp`; the choices themselves live in M3.

### M2: Profiles and persistence
- **Model / effort:** Opus 5.5, high. Sets the profile architecture every later milestone depends on.
- `GradingProfile` protocol, `ProfileRegistry`, `QualificationReport` types, default weighted-mean term estimate. Test-only profile `TestGrades16`. Abitur BW profile **skeleton** (scale, terms, levels, kinds with default weights D-03, subject catalog with tags, state type) without calculations.
- `Store` actor: load/save atomic, schema version, migration scaffold, corrupt-file handling, backup rotation, export/import.
- **Done when:** a workspace for either profile can be created, saved, reloaded; the guard script knows the AbiturBW identifiers.
- **Tests:** estimate with weights (Klausur 1, Test 0.5, GFS 1) gives exact rationals; scale normalization for higher- and lower-is-better scales; store round-trip in a temp dir; corrupt file is moved aside, not overwritten; backup rotation keeps the right files; migration v1→v1 identity with a stored fixture file.
- **As built (2026-12-16):**
  - `Grading/`: `GradingProfile` (§5.4) with `ProfileDescriptor`, `TermTemplate`, `CourseLevel`, `AssessmentKind` (default weight, `isStudyTarget`, `isFinalExam`), `SubjectTemplate` (tags). Names are `LocalizedStringResource` (Foundation, so Core stays UI-free; resolved from the app's catalog). Extension: default `termEstimate` = weighted mean, `estimateInput(for:)` (skips cancelled, ungraded, final-exam and unknown kinds; own weight else kind default; the caller narrows to one course; term derivation from dates is M7), `makeSelection()`, `makeWorkspace(trackingStartedAt:)`, `matches(_:)`. `TermEstimateInput.weightedMean(on:)` / `mean(on:)`: exact, only valid numeric grades with weight > 0, `nil` for no basis or overflow. `QualificationReport` types: `ReportValue/Section/Row/Cell`, `ReportAmount` (incl. `.missing`), `ReportText` (localized vs. verbatim user data), `ValueState` (D-43), `PassCheck` (passed/failed/open), `Provenance` (counts + kind), `ProjectionPolicy` (placeholder cases `knownValuesOnly`/`projectMissing` until M4), `SetupIssue`. `ProfileRegistry.shipped` = [AbiturBW]; injectable for tests; lookup by id + rule set.
  - `Profiles/AbiturBW/` skeleton: scale 0–15 (R-01), four half-years (R-03), levels `lf`/`basis`/`wahl`, kinds `klausur` 1, `test` ½, `gfs` 1, `other` 1 (D-03) plus the six `abi.*` final-exam kinds; all kinds default to study target. `AbiturBWKeys` holds every stored key. `Rules.swift`: R-01 points range, **V-12** (`rulesetVersion`, `supportedCohorts = 2028...2028`), **V-13** catalog (36 subjects, incl. V-07 `max2courses` and V-10 `nwt-informatik`). `AbiturBWState` as §5.5 (`CourseKey`, `BesondereLernleistung` with placement automatic/blockI/blockII/notCounted, `ExamAssumption` = points per exam kind key); `state(of:)` rejects other profiles, newer state versions and cohorts outside V-12. `setupIssues` returns [] and `qualification` nil until M3/M4. en + de strings for all of it in `Localizable.xcstrings` (manual extraction state).
  - `Persistence/`: `Store` actor (`steady.json`, `timer.json`, `Backups/`). `load()` → `.loaded`, `.empty(latestBackup:)`, `.corrupt(movedTo:latestBackup:)` (file moved to `steady.corrupt-<UTC stamp>.json`), `.unsupported(problem, latestBackup:)` (newer schema, unknown profile or failed migration: file untouched, store read-only). Every successful load backs up the raw bytes before migration (skipped when identical to the newest backup); `save` refuses before `load` and while read-only; `restore(_:)` and `importDocument(from:)` validate fully first, then back up the current file (`before-restore`/`before-import`), then write. `export(_:to:)`. Timer file read/write/clear; a corrupt one is moved aside. `BackupRotation`: the 10 newest, then the newest of each older calendar week (clock's calendar), max 20; names `steady-20261216T001057Z-launch[-n].json`, date from the name. `Migrations`: pure steps on a `JSONValue` tree, `steps` empty at v1. `DocumentCodec` is shared by load, import and restore.
  - `Foundation/`: `JSONValue` (for migrations and embedded state); `JSONCoding.makeCompactEncoder()`; `Identifier: CodingKeyRepresentable` (ID-keyed dictionaries encode as JSON objects). **M1 open point resolved:** `ProfileSelection.state` is now stored as embedded JSON (readable in exports), canonical compact bytes after decoding.
  - `Scripts/profile-guard.sh`: a guard per profile; AbiturBW terms plus every stored key as a quoted literal (generic words `test`, `other`, `none` excluded); allowed in `*/Profiles/AbiturBW/`, `SteadyCore/Grading/ProfileRegistry.swift`, `Steady/Profiles/ProfileUIRegistry.swift`. `AbiturBWGuardTests` runs the guard on every stored key, so a new key can't be forgotten. `test-scripts.sh` has 22 checks.
  - Tests: 115 in 14 suites. Test-only `TestGrades16` (1–6, lower is better, overrides the estimate with a plain mean, no qualification). Fixture `SteadyTests/Fixtures/workspace-v1.json` (fixed IDs): v1→v1 identity, and a test that fails if the stored encoding changes without a migration.
  - Decisions taken 2026-12-16 (owner delegated them): keep the `fremdsprache-spaet` tag (M3's R-13 check needs to recognise late-starting languages); keep the English subject/kind names as drafted (review in M11); every kind defaults to study target (all graded work is something to prepare for; editable per assessment); skip a launch backup whose bytes equal the newest backup (D-23 updated); `load()` fails if the launch backup can't be written (data safety over convenience, K-2); M1 deviations accepted (`GradeScale.format` without `style`, `Clock.timeZone` derived from the calendar).
  - Left for later milestones: debounced save (~0.5 s) and save on quit (M5 AppModel wiring); Erase all data and Reveal backups (Settings UI). The app does not use the store yet.

### M3: Abitur BW calculator (pure)
- **Model / effort:** Opus 5.5, xhigh. Correctness-critical rules and the optimizer; mistakes reach students.
- `Rules.swift` with R-01…R-22 and V-01…V-12 as named constants/functions; Block II per-subject results (R-14…R-18), Block II checks (R-19), Block I evaluation for a given selection (R-10…R-12), Anlage 3 table (R-21), setup checks (R-04, R-13).
- The optimizer (§6.5).
- **Done when:** F1 produces exactly 377 / 193 / 570 / 2,5 with Deutsch + Physik doubled; all F3 cases give the expected pass/fail with the right failing check.
- **Tests:** F1, F3, F4 (Anlage 2 table all 256 cells, Anlage 3 vs. formula for 300…900, optimizer vs. brute force on ≥ 500 random small cases with a fixed seed).
- **As built (2026-12-16):**
  - All new code in `SteadyCore/Profiles/AbiturBW/`. `Rules.swift` now holds R-02…R-21 as named constants and functions (R-05, R-20, R-22 are informational doc comments) and every [Verify] default: V-01 `blockIResult`, V-02 `foreignLanguageWrittenWeight`/`kommunikationWeight`, V-03 `foreignLanguageWrittenResult`, V-04 `writtenPracticalResult`, V-05 `oralPartWeight`/`practicalPartWeight`/`oralPracticalResult`, V-06 `zeroFailsWhenCounted`/`zeroFailsWhenCompulsory`, V-07 + V-10 + V-13 catalog, V-08 `bllCountsAsExamSubject`, V-09 `geoGKRequirement`, V-10 `countsAsSecondScience`, V-11 `bllGesamtnote`, V-12 rule set/cohorts, and the new V-14…V-17 (owner defaults, 2026-12-16): `bllCountsAsUnderpointCourses`, `lateForeignLanguagesCountForTwoLanguages`, `isCompulsoryForZeroCheck`, `oralWithAdditionalResult`. Anlage 3 is stored as a 31-row table (`finalGradeTable`). All official rounding goes through one `roundOfficial` (half up, `Rational`), no `Double`.
  - `AbiturBWPlan`: the setup without grades (subjects with catalog tags and level per half-year, oral subjects, BLL); `AbiturBWProfile.plan(for:)` builds it from a workspace (terms by `index`; enrollments outside Hj 1–4 or of unknown subjects are left out).
  - `AbiturBWBlocks.swift`: inputs (`AbiturBWValues`: whole points per course, `AbiturBWExamParts` per exam subject keyed by kind), `AbiturBWBlockI.evaluate` (a given selection → P, E_I, R-12 checks), `AbiturBWBlockII.result`/`evaluate` (R-14…R-19), `AbiturBWCheck` (id, value, bound, rule refs; R-19's "three with ≥ 20, two of them written" is two checks), `AbiturBWCalculationError`, `AbiturBWRequirement`, `AbiturBWCountReason` (D-05, in R-06 order).
  - `AbiturBWOptimizer.swift`: `AbiturBWRequirements.mandatorySets` lists every way to meet R-06 (choices between subjects enumerated; within a subject, the best Kunst/Musik pair and the best Geo course for LF Wirtschaft). `AbiturBWCalculator.calculate` tries each BLL placement × mandatory set, fills the free slots with the highest courses (ties: earlier half-year, then subject order), tries the 3 doublings, keeps the best by (passes, E_I + E_II), first wins on ties. Returns `AbiturBWOutcome` (selection with reasons, BLL placement, both blocks, total, grade, checks). Block II is `nil` while fewer than five exam subjects are chosen.
  - `AbiturBWSetup.swift`: `setupIssues` for R-04 (count and four half-years: errors; core subjects: warning), R-13 (oral subject count, eligibility, not an LF, GK/Geo four half-years: errors; fewer than two chosen: warning; Deutsch/Mathematik and the three Aufgabenfelder: error only once the open slots can't fix it; 40-course limit: error), R-18 (fixed Block II BLL with nothing to replace), R-06 requirements and < 40 courses (errors, ref R-06), V-07 (warning). 21 new strings in en + de.
  - Interpretations (no new rules; flag if wrong): the calculator needs complete whole-point values (estimates and projections become whole points in M4); the R-06 "Geo/GK compulsory courses" are all of the user's Basisfach Geo/GK enrollments, except with LF Geo/GK (V-09) or LF Wirtschaft (R-08), and V-09 wins over the Wirtschaft rule if both apply; R-04's core list uses the `fremdsprache` and `naturwissenschaft` tags (not NwT/Informatik); an oral subject "Basisfach of the Pflichtbereich" = catalog tag `pflicht` + a Basisfach enrollment; with BLL placement `automatic`, Block II is tried only in place of one of two chosen oral subjects; a BLL fixed to Block II with one oral subject chosen fills the free slot.
  - Tests: 170 in 18 suites (55 new). F1 exactly 452 / 377 / 193 / 570 / 2,5, Deutsch + Physik doubled, Musik Hj 3/4 not counted, reasons per course; every F3 case (incl. a BLL fixture built from F1's values with LF Geschichte: 567 / 573 in Block I / 583 in Block II); F2's mandatory set = 32; F4: all 256 Anlage 2 cells against an independently generated table, Anlage 3 vs. formula for 300…900, and the optimizer vs. an exhaustive bit-mask search (its own reading of R-06/R-08) on 600 random cases with a fixed seed (~230 passing, ~195 failing, ~175 with no legal set, ~160 with a BLL). Two deliberately broken optimizers were caught by it (46 and 82 failures). A test checks every `abiturbw.*` key in the profile sources has en + de strings.
  - Not in M3 (M4): `qualification(_:projection:)` still returns `nil`; no `PassCheck`/report mapping or explanation texts yet.

### M4: Projection engine
- **Model / effort:** Opus 5.5, high. Projection policy and provenance are subtle.
- Fill policy D-04 (official > estimate > subject average > override), exam assumptions, provenance counting; `qualification(_:projection:)` returns the full report.
- **Done when:** F2 (with only three Klausuren) yields a complete projected report with correct provenance and a sensible optimizer choice, and the report updates when one value changes.
- **Tests:** F2 snapshot of the counted set and totals; provenance counts; an override beats the average; an official grade beats the estimate; empty subject with no data → shown as "no basis yet", not as 0.
- **As built (2026-12-16):**
  - Owner decisions before coding (PLAN contradicted itself; recorded in D-04): strict D-04, so a subject with no known course stays "no basis yet" and the report's totals stay open until every course has a value; precedence official > estimate > override > subject average (the M4 bullet's "subject average > override" order was wrong); the average is per course (official, else estimate); estimates and averages become whole points half up. **Done-when reworded accordingly:** F2 with only its three Klausuren gives an *open* projected report (Deutsch/Chemie/GK projected, the other 32 courses "no basis yet"); F2 becomes complete once each other subject has one Hj-1 Klausur and Astronomie (from Hj 3) has overrides (`AbiturBWWorkspaceFixture.f2Complete`).
  - `SteadyCore/Grading/Projection.swift` (generic, profile-agnostic): `ProjectionPolicy` (moved here, final: `knownValuesOnly` / `projectMissing`), `CourseKey` (moved from the Abitur state file; stored form unchanged), `CourseValue` (`official` / `estimate` / `projected(_, .override | .subjectAverage)` / `missing`), `CourseValues` (every enrolled course, subject averages, provenance) and `GradingProfile.courseValues(_:policy:overrides:)`. Only assessments with a `termID` count (deriving it from the date is M7). `Provenance` gained `missingCount`, `init(states:)` and kind `.incomplete`; `ValueState.weakest(_:)`.
  - `AbiturBWProjection.swift`: `AbiturBWProfile.projection(_:policy:)` gives every course (value + whole points), every exam subject's parts (graded result, the latest if several > user assumption > D-04 subject average; the additional oral exam only when taken or assumed; every required part, so Kommunikation and practical parts too) and the calculator's outcome or error. `AbiturBWProjection.wholePoints` is the named rounding convention (not an Abitur rule, so not in `Rules.swift`).
  - `AbiturBWReport.swift`: `qualification(_:projection:)` now returns the full report (`nil` only for an unreadable state or an unsupported cohort): section `blockI` (subjects × Hj 1–4, D-43 states, counted / not counted / ×2, totals P and E_I, the BLL when it counts in Block I), `blockII` (exam subjects × the parts that occur + "Result (×4)", role notes, the BLL row and the replaced subject when it goes to Block II, E_II), `total` (Gesamtpunktzahl, Durchschnittsnote = headline), and all nine R-12/R-19 checks with figure, bound and rule IDs, `open` while unknown (the examMinimum text carries R-19's consequences). Estimate cells show the exact value (one decimal, D-03) although the calculation uses it rounded; projected cells show the whole points used. 38 new strings in en + de; the catalog test now also checks that en and de have the same `%lld` placeholders.
  - M3 code touched (behaviour unchanged when not asked for): `AbiturBWCalculator.calculate(_:values:examsMayBeIncomplete:)` leaves Block II `nil` instead of throwing when exam parts are missing, so Block I shows after the Hj-4 report and before the exams; then an automatic BLL placement isn't tried in Block II. `AbiturBWCheck.ID` now owns each check's bound and rule refs (`blockI`/`blockII` lists), used by the calculator and the report. `AbiturBWProfile.courseTerms` shares the enrollment logic of `plan(for:)`. `AbiturBWKeys.Kind.examParts`.
  - Tests: 199 in 20 suites (29 new). F2 open (provenance 3 estimates / 12 projected / 34 missing, every check open, "no basis yet" cells, not 0); F2 complete snapshot: doubled Deutsch + Chemie, not counted Religion Hj 3/4 and Musik Hj 3/4, 32 mandatory, P 508, E_I 423, E_II 200, total 623, 2,2, provenance 11 / 38 / 0; one changed Klausur (Sport 13 → 3) moves Sport out and gives 415 / 615 / 2,2; Chemie 4 fails the Leistungsfach check; override beats the average (and not the estimate); official beats the estimate; whole-point rounding; exam precedence and V-17 with an assumed additional oral; Sport as oral subject projects both parts; F1 entered as official grades gives 377 / 193 / 570 / 2,5 under both policies; F1 without exams shows Block I 377 with Block II open; BLL in Block I (442) and in Block II (replaces Englisch, 216); unreadable state. Generic `ProjectionTests` with `TestGrades16` (lower is better). Two deliberate mutations (override before estimate, rounding down) were caught.
  - Not in M4: deriving an assessment's half-year from its date (M7); the D-11 note, "How this is calculated" and the provenance banner text (M9 views); BLL parts don't count in provenance (they are entered facts).

### M5: Design system and app shell
- **Model / effort:** Opus 5.5, high. Design taste and the accent decision.
- Tokens (D-40, D-41): canvas/surface steps, text roles, accent light/dark/Increase Contrast, finalized with a WCAG contrast check in Core (pure). Typography (tabular numerals), spacing, separators, `StateMarker` styles (D-43). Main window `NavigationSplitView` with empty sections, Settings scene skeleton, AppModel wiring to the Store.
- Accent decision: compare #FF9A2D and #F58209 on dark and light surfaces (and in the icon later); record the final values in D-41.
- **Done when:** the app launches into an empty but styled window in dark and light; Increase Contrast variant works.
- **Tests:** contrast-ratio function against known pairs; every text token ≥ 4.5:1 on its surfaces.
- **As built (2026-12-16):**
  - Accent decided with the owner (D-41 updated): #FF9A2D dark, #F58209 light (below 3:1, accepted), #B34D00 light + Increase Contrast. No [Verify] item touches M5.
  - Core, new folder `SteadyCore/Design/` (pure, `Double` allowed: display only): `SRGBColor` (hex, WCAG relative luminance), `contrastRatio`, `ContrastMinimum` (text 4.5, non-text 3.0); `Appearance` (dark, light, both with Increase Contrast); `Palette` per appearance: `canvas`/`surface`/`raised`, `separator`, `textPrimary/Secondary/Tertiary`, `accent`, `onAccent`, warm neutrals. `accentBelowNonTextMinimum = [.light]` is the one recorded exception.
  - Core `Persistence/SaveCoalescer` (`@MainActor`, generic): `submit` restarts the ~0.5 s delay (`SaveTiming.debounce`), the latest value is written, writes never overlap, `flush()` writes at once; a failed write stays pending for the next try (K-2). Closes the M2 leftover "debounced save and save on quit".
  - App `DesignSystem/`: `SteadyColor` tokens as a `ShapeStyle` (`PaletteColor`) resolved from SwiftUI's `colorScheme` + `colorSchemeContrast`, so Increase Contrast picks its own palette (`NSAppearance(named:)` can't build the high-contrast appearances, so a dynamic `NSColor` couldn't be checked; the environment is SwiftUI's own signal). `SteadyFont` (system text styles, tabular numerals for everything that can show a number), `Spacing` (4-pt scale), `Radius`, `Hairline` (one pixel). `MarkedValue` + `CountingMark` for D-43 (official regular; estimate "≈" + secondary; projected italic + dotted underline; not counted "(07)"; counted accent dot; counted twice dot + "×2"), read by VoiceOver as one element ("9,4, estimate"). `PrimaryButtonStyle` (accent fill, `onAccent` label, no animation), `EmptyStateView`, `NoticeBar`. `AccentColor` asset with the four variants (system controls use it when the user's accent is Multicolor); `ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME` in `project.yml`.
  - App shell: `AppDelegate` owns `AppModel` and loads it at launch; quitting waits for `saveBeforeQuit()`, and if saving fails an alert offers "Don't Quit" / "Quit Anyway". `AppModel` (`@MainActor @Observable`): `dataState` (loading, notSetUp, ready, setAside, unsupported, failed), the workspace snapshot, `latestBackup`, `saveFailed`; `update(_:)` is the one edit funnel (only when `ready`). With no data file nothing is created (onboarding, M6); a corrupt or unsupported file shows a quiet `NoticeBar` (restore UI later). Logs carry no user data (error text `.private`).
  - `MainWindowView`: `NavigationSplitView` with Upcoming, Subjects, Study Log, Insights and the profile's report section, each an empty state on the canvas colour; selection kept in `@SceneStorage`; the section name is the window title. The report section's name and symbol come from the new `Steady/Profiles/ProfileUI.swift` protocol via `ProfileUIRegistry` (`AbiturBWUI`: "Abitur"; generic "Report" with no workspace yet). `toolbar(removing: .title)` needs macOS 15, so the title stays in the toolbar, not repeated in the page.
  - `Settings` scene skeleton: General, Menu Bar, Notifications, Profile, Data, About; only About has content (version, "Check for Updates…" opens the allowlisted releases page via `NSWorkspace`). The menu bar placeholder got "Settings…" (⌘,). 43 new strings in en + de.
  - Tests: 218 in 23 suites (19 new). Contrast against known pairs (21:1, #767676/#777777 on white, primaries); every text role ≥ 4.5:1 on every surface in all four appearances; `onAccent` ≥ 4.5:1 on the accent; accent ≥ 3:1 except the recorded light exception (≥ 2.2); Increase Contrast separators ≥ 3:1; the `AccentColor` asset equals the palette; save coalescing (latest value once, immediate flush, no double write, failed write retried, newer value wins).
  - Verified: the Debug app launches with no data file and writes nothing (empty `Application Support/Steady`). The design-system views rendered with `ImageRenderer` in dark and light look right. Not verified by me: the live window, Settings and Increase Contrast. The menu bar item can't be clicked by automation, so these are a manual check.

### M6: Onboarding and Abitur setup
- **Model / effort:** Sonnet 5.5, high. Large UI flow with validation; patterns are set by M5.
- §7.1 flow, language selection with relaunch (R-UI-1), Abitur setup with inline setup issues, notifications and login-item toggles (persisted; the actual registration is wired in M10 for notifications, here for the login item using Hush's `SMAppService` pattern).
- **Done when:** a fresh install can be set up as F2 in under 3 minutes; relaunch in German shows German UI; setup errors block "Continue" only for R-13 errors.
- **Tests:** setup validation unit tests (Core); view-model tests for step navigation; manual run in both languages.
- **As built (2026-12-16):**
  - Owner decisions before coding: the Seminarkurs is offered only as the BLL (§13); the Dock icon also shows during onboarding (D-25).
  - Core: `Setup/OnboardingFlow` (step order and blocking; here rather than in an app view model because the test target has no host app), `Setup/AppLanguage`, `Workspace.adoptSetupFacts` and `removeUnenrolledSubjects` (a subject that loses its courses is archived if it has exams, grades or study time, else removed). `GradingProfile` gained `makeSetupWorkspace` and `applySetup`; `SetupIssue.blocksSetup` is set only for R-13 errors, which includes the Leistungsfach count (tagged R-04 and R-13). `Calendar.noon(of:)`: days entered without a time are stored at noon.
  - `AbiturBWSetupEditing.swift`: the setup screen's edits on a draft workspace. Levels follow the catalog (Pflichtbereich → Basisfach, Wahlbereich → Wahlbereich; only Pflichtbereich subjects can be a Leistungsfach, R-03). A new setup ticks Deutsch, Mathematik, Geschichte, GK (Hj 1, 4) and Geographie (Hj 2, 3). Half-year dates are prefilled as 1 Aug–31 Jan and 1 Feb–31 Jul (2026/27 and 2027/28), a prefill and not a rule. No new [Verify] defaults.
  - App: onboarding in its own AppKit window (`Features/Onboarding/`), opened at launch when there is no data file, and from the popover and main window until setup is done. Nothing is stored before "Finish"; closing the window keeps the draft until the app quits. If the data file is missing but a backup exists, the first steps offer to restore it (§4.3). The language step writes `AppleLanguages` and relaunches (`LanguageSwitch`); onboarding resumes at step 2. Login item: `Services/LoginItem` (`SMAppService`, as Hush), registered at "Finish" (D-46). Reminder on/off and time are saved in `UserDefaults` only; nothing is scheduled until M10.
  - `ProfileUI.setupView(workspace:)`; `Profiles/AbiturBW/AbiturBWSetupView` (one subject list with an advanced-course box and four half-year chips per row, oral subjects, BLL). `SetupIssuesView` is generic. Settings: General (language with relaunch, launch at login), Notifications, and Profile (the same form on a draft, with Save/Revert). 78 new strings in en + de.
  - Found by running it: `NSApp.terminate` called from inside a task blocks the main queue, so the save on quit never ran and the old instance hung; the relaunch now sends `terminate` from the run loop.
  - After the owner's run (2026-12-16; setup took just over 1 minute, everything worked): macOS's date picker was too small, so dates now use `DesignSystem/DateField`, a date button with a large month calendar (week start from the region, today outlined, arrow keys move the day, a field for typing). The month layout is `Calendar.monthWeeks` in Core; 5 more strings.
  - Tests: 241 in 27 suites (23 new): step navigation, blocking, language preselection, subject archiving, merging an edit into newer data, F2 built through the screen's edits (no issues, 32 mandatory courses), Seminarkurs not offered, store round trip, month layout.
  - Verified on macOS 27 with a copy under its own bundle ID: the relaunch from onboarding and from Settings; German and English UI and date formats; F2 set up through the window and saved as expected; restart without onboarding; an edit saved in Settings; restoring a backup.
  - Not verified: R-UI-1 on macOS 14 and 26; registering the login item (switched off in the test run); the menu bar popover's "Set Up Steady…"; light mode, Increase Contrast, VoiceOver and keyboard-only use.
  - Known gaps for later: exams typed in during setup are saved but the Upcoming list arrives in M7 (it still says "No exams yet"); their half-year is derived in M7; half-year dates aren't checked for order or overlap.

### M7: Exams, grades and subjects
- **Model / effort:** Sonnet 5.5, medium. Straightforward CRUD screens on existing foundations.
- Upcoming list, exam editor, grade entry (points picker), official half-year grade entry, Subjects view with the half-year grid and estimates.
- **Done when:** the owner's real Klausuren can be entered and the Subjects grid shows ≈ estimates with one decimal and German formatting.
- **Tests:** Core tests for term derivation from dates, "needs a grade" selection, upcoming ordering; view-model tests for editing and undo.
- **As built (2026-12-16):**
  - Owner decisions before coding: study time (Upcoming rows, exam detail, Subjects totals) and "Start timer" come with M8; a date outside every half-year gives no half-year (the editor says so), and of overlapping half-years the earlier wins; the weight is picked from 0, ¼, ½, 1, 1½, 2, 3 or the kind's default (0 = doesn't count); subject names after a language change are left to M11.
  - No [Verify] item changes M7: Abitur exam parts are entered as separate raw points and combined by the M3 calculator.
  - Core: `Study/ExamSchedule` (half-year from the date; exam moment = start time, else the last second of the day; "Upcoming" by week, ties in creation order; "Needs a grade" most recent first; cancelled exams in neither). `Editing/`: `WorkspaceEdit` (one exam or official grade, invertible, so undo leaves later changes alone), `WorkspaceEditor` (`UndoManager`), `AssessmentDraft`. `GradeEstimate.formatted` (one decimal, half up, exact). `courseValues`, `qualification` and the Abitur `projection` now take a `Calendar`, so estimates include exams without a stored half-year. New `GradingProfile.gridValues`: the Subjects grid shows the same projected numbers as the report (Abitur: overrides, whole points).
  - App: `Features/Upcoming` (grades can be entered in the "Needs a grade" rows), `Features/Exams` (list, editor sheet, grade picker; ⌘N, ⌘Z/⇧⌘Z; double-click or Return edits, ⌫ deletes), `Features/Subjects` (grid; per subject official grades and exams). 38 new strings in en + de.
  - Found by running it: a `@State` binding passed into the split view's detail column didn't redraw it, so a subject couldn't be opened; the selection now lives in an `@Observable` object (`MainNavigation`).
  - After the owner's run (2026-12-16): buttons next to a primary button (exam editor Cancel and Delete, onboarding Back, Settings › Profile Revert) use a `SecondaryButtonStyle` with the same height. A centred card instead of the editor sheet was tried and reverted by the owner: the editor stays a system sheet, which macOS hangs from the toolbar.
  - `.onDeleteCommand` alone didn't delete on ⌫ (it needs the list to have keyboard focus, which selecting a row doesn't always give), so `ExamList` also has a ⌫ shortcut that is on while an exam is selected. Checked in the test copy on Upcoming and in a subject, with undo.
  - Tests: 255 in 29 suites (14 new).
  - Verified on macOS 27, German, dark, with a copy under its own bundle ID and made-up data: Upcoming, grid (≈ 14,0 for a Klausur 15 and a Test 12), subject detail, new and edit sheets, setting an official grade, deleting an exam, undo of both, File › New Exam.
  - Not verified: the owner entering the real Klausuren (done-when); English UI, light mode, Increase Contrast, VoiceOver and keyboard-only use of the new screens; entering a grade in a "Needs a grade" row by hand.

### M8: Study timer and menu bar
- **Model / effort:** Opus 5.5, high. Timer state machine, sleep/quit gaps and menu bar edge cases.
- Timer state machine in Core (start, pause, resume, stop, change subject, heartbeat, sleep/quit gap handling), auto-assignment (§5.7), attribution (§5.6), menu bar label formatting (§7.2, both modes, en/de), popover UI, manual session add/edit in the Study log.
- **Done when:** the label reads `Physik · 4d` / `● 0:42 Physik` correctly across midnight and wake; a running timer survives app quit; moving an exam re-attributes sessions.
- **Tests:** Core with a fake clock: every timer transition; gap > 30 min prompts; < 1 min discarded; label strings for 0/1/n days, with and without time, past-time drop-off, truncation, short mode, both languages; attribution after moving/deleting exams; auto-pick ties.
- **As built (2026-12-16):**
  - Owner decisions before coding: a session over six hours asks "Keep All" or "End Then" with a date-and-time field the user sets, prefilled with the moment the session reached six hours (the gap question's "End at" stays the last heartbeat); a subject's study time per half-year goes by the day each session starts, and time on days outside every half-year counts toward none.
  - No [Verify] item touches M8 (all are Abitur calculation rules).
  - Core `Study/StudyTimer.swift`: `TimerRules` (gap 30 min, long session 6 h, minimum 1 min, heartbeat 60 s; product rules, not grading rules) and the state machine as `RunningTimer` methods: `started`, `pause`, `resume`, `changeSubject` (the whole session moves, a pin is dropped), `heartbeat`, `keepGap`, `stop(at:endingAt:keepsLongSession:)` → `.saved(StudySession)` / `.tooShort`, throwing `TimerQuestion.gap(since:)` / `.longSession(suggestedEnd:)`. **A heartbeat after a gap > 30 min changes nothing**, so the question survives wake, quit, crash and relaunch until answered; pausing or stopping with an open gap asks first. Ending at a chosen moment trims later intervals. A clock that went back adds no time.
  - Core `Study/StudyAttribution.swift`: `StudyAttribution` (§5.6: a pin to an existing exam wins, else the first non-cancelled study-target exam of the subject whose moment is at or after the session's end, ties in creation order; graded exams still collect time; running timer as an extra session), `sessions(countingToward:)`, `studyTime(onDayOf:)` (sessions cut at midnight), `studyTimeByTerm(of:)`. `TimerAssignment.suggestedSubject` (§5.7; archived subjects skipped; fallback: the subject of the session that ended last).
  - Core `Study/MenuBarLabel.swift`: `.icon` / `.exam(name:days:)` / `.timer(name:minutes:isPaused:)`; the next exam is the first one on the Upcoming page (not cancelled, moment ≥ now); `shortName` else name, cut to 12 characters with "…"; `text(short:strings:)` builds `Physik · 4d`, `● 0:42 Physik`, `❚❚ 0:42 Physik` and the short forms; the words come from the catalog (`menubar.today/.tomorrow/.days`, de "heute", "morgen", "%lld T") through `MenuBarStrings`. `nextChange` gives the next minute while running, else the earlier of the exam's drop-off and midnight.
  - Core `Editing/`: `WorkspaceEdit.session` (add, change, delete, invertible), `SessionDraft` (spans, problems: no time, end before start, overlap, under a minute; another subject drops the pin; a new session is the hour up to now).
  - App `AppModel`: the timer, `timerQuestion`, `timerStoppedTooShort`; `timer.json` is written after every change and with the heartbeat each minute, in order. Stopping first writes the timer paused with exactly the session's time, then saves the data file, then removes `timer.json`; if saving fails the paused timer stays on disk and is rewritten after the next successful save (K-2). The timer works only while the data is `ready`.
  - App `StatusItemController`: the label text (monospaced digits, the running dot in the accent, D-41) or the icon, a VoiceOver label ("Steady, next exam: …", "Steady, timer running: …"); redrawn on data and timer changes (Observation), at `nextChange`, on day change, wake (also checks the timer), time zone change and Settings changes. `MenuBarPopover`: timer block (subject menu with the automatic pick, 0:42:13 clock, Start/Stop ⌘T, Pause/Resume, today's total, the under-a-minute note, the timer's question inline), next three exams with countdown and study time, up to three "Needs a grade" rows with the grade picker, footer.
  - App pages: `Features/StudyLog/` (sessions by day with totals, each row shows its times, the exam it counts toward and a pin mark; add/edit sheet with subject, time blocks, "Counts toward" (Automatic (…) or a pinned exam) and a note; ⌫ deletes, ⌘Z undoes). Study time in Upcoming and subject rows ("1 hr, 20 min studied"), the exam editor ("Study time" with the counted sessions and total), and the subject's half-year cards. Toolbar Start/Stop Timer; File › Start Timer / Stop Timer ⌘T while the main window is in front (off otherwise, so the popover's ⌘T works). The timer's question also shows on top of the main window. Settings › Menu Bar: label with the subject or short (D-44).
  - 64 new strings in en + de.
  - Tests: 305 in 33 suites (50 new): every timer transition, the gap boundary (30 min exactly is no gap), keep/end answers, the six-hour boundary and suggested end, a gap followed by a too-long end, timer.json round trip; attribution (time vs. end of day, at-or-after, cancelled/non-target, ties, later exam attaches, move/delete/cancel re-attributes, pin and fallback), today's total across midnight, half-year totals, auto-pick (ties, drop-off, fallbacks); label in en and de from the real catalog (0/1/n days, DST, drop-off, icon, truncation, timer running/paused, short mode, next change); session drafts and undoable session edits.
  - Verified on macOS 27 with a copy under its own bundle ID and made-up data (German): the label read `mathematik · morgen` with the VoiceOver text; a running timer from `timer.json` showed `● 0:42 physik`, moved to 0:43 after a minute with the heartbeat written; it survived a normal quit and relaunch; with a 45-minute gap the heartbeat stayed where it was.
  - Fix after the owner's first run (2026-12-17): on the Study Log page the sidebar disappeared. Cause: the page wrapped `EmptyStateView` (which fills the page) in `fixedSize(vertical:)`, so the split view grew taller than the window (1661 pt in a 600 pt window) and the sidebar rows were pushed out of sight; the M6 not-set-up page had the same wrapper. `EmptyStateView` now takes its button itself and neither page wraps it. The "Add Session" toolbar icon was blank too: `clock.badge.plus` isn't an SF Symbol; it is now `text.badge.plus`. Checked in the test copy: Study Log empty and with sessions, and the not-set-up page, all with the sidebar showing.
  - Not verified: anything inside the popover and the new main-window parts (the item can't be clicked by automation, and the window is only reachable from it); the label across midnight and real sleep/wake on a live Mac; English UI, light mode, Increase Contrast, VoiceOver and keyboard-only use of the new screens.

### M9: Abitur report screen
- **Model / effort:** Opus 5.5, high. Dense, correctness-sensitive presentation of the calculation.
- §7.3 Abitur view on top of M3/M4: grid with counted/uncounted/doubled markers, blocks, total, grade, checks, explanations, provenance banner, inline overrides, D-11 note.
- **Done when:** F1 entered by hand shows a screen matching the Zeugnis Muster numbers; F2 shows a projection with clear markers.
- **Tests:** report-to-view-model mapping tests; manual comparison with LF28 p.52; VoiceOver pass on the grid.
- **As built (2026-12-17):**
  - Owner decisions before coding: inline assumptions cover both projected half-year courses (`projectionOverrides`) and projected Abitur exam parts (`examAssumptions`); points show plain ("7", "(7)"), not two-digit like the Zeugnis.
  - No [Verify] default changed. The screen shows results that rest on V-01 (Block I rounding), V-02/V-03 (Speaking column, 3 : 1), V-04/V-05 (practical parts), V-06/V-16 (two 0-point checks), V-08/V-11/V-14 (BLL), V-09 (GK reason), V-10/V-15 (second language or science reason) and V-17 (additional oral); the cell details and "How this is calculated" cite these V-IDs next to the rule IDs.
  - Core, generic (`Grading/`): `QualificationReport.method` ("How this is calculated" as `ReportNote`s: text + rule IDs); `ReportCell.details` (where the value comes from and why it counts or not, D-05) and `ReportCell.assumption` (`ReportAssumption`: an opaque profile key + the user's value). `GradingProfile` gained `assumption(for:in:)` and `applyingAssumption(_:for:to:)` (defaults: none). `WorkspaceEdit.assumption` is undoable like the other edits and touches only the profile state; `Workspace.apply` takes the registry for it (default `.shipped`). New `ReportPresentation`: the report as the screen shows it (numbers formatted for a locale with exact half-up decimals, D-43 marks, key figures = the last figure with a maximum per section, check counts, provenance, method), pure so the mapping is tested without a host app.
  - Abitur: `AbiturBWAssumptions.swift` (keys `course:<subject>/<term>` and `exam:<subject>/<kind>`; whole points 0–15 or `nil`; an exam assumption with no parts left is removed). `AbiturBWReport` fills the details (estimate "used as N points", your assumption, subject average, no basis yet; the `AbiturBWCountReason` in words with R-06/R-07/R-08/V-09/V-10/V-15, "counts twice" R-09, "not counted" R-06; exam results with R-14…R-17 and V-IDs; replaced by the BLL R-18/V-08), offers an assumption only on cells without an official grade, graded work or exam result and only with `.projectMissing` (D-04: an override never replaces an estimate), and writes the method with this report's figures (e.g. "Here: 452 × 40 ÷ 48, rounded, is 377 points"). 33 new `abiturbw.*` strings.
  - App: generic `Features/Report/ReportView` (shown for the report section): headline grade with Block I / Block II / total "of 600/300/900", check counts, the D-11 note; provenance banner (plural strings) with a marker legend; setup problems with a link to Settings; each section as a grid (accent dot, "×2", "(7)", italic projected, "≈" estimates, "–" no basis yet) and its totals; checks with a status shape (no extra hue), explanation and rule IDs; "How this is calculated" disclosure. Every cell is a button (click, Space or Return) with a popover: value, state, details with rule IDs and, where allowed, "Your assumption" (Automatic or 0–15), undoable with ⌘Z. VoiceOver: each cell reads "subject, column: value, state, counting" with a hint; figures and checks read as one element. The calculation runs only when the workspace or language changes. `ProfileUI` keeps no custom report view: the report is generic (§5.4). About 30 new app strings in en + de.
  - Tests: 322 in 35 suites (17 new). Generic mapping (German/English formatting, exact 2,35 → 2,4, marks, missing never 0, key figures, check counts, cell ids, a profile without assumptions); F1 entered by hand: 2,5, 377 / 193 / 570, 452, Deutsch + Physik ×2 in all half-years, Musik Hj 3/4 not counted, GK/Geo half-years, 40 counted courses, Block II 41/44/40/28/40, nothing to assume, reasons and rule IDs, method figures; F1 without exams (open with known values only, projected exam parts assumable); F2 open (provenance 3/12/34, "13,0" estimate, "no basis yet", assumable cells) and complete (2,2, 423/200/623, doubled Deutsch + Chemie, Religion/Musik Hj 3/4 not counted, Astronomie override shown as the assumption); course and exam assumptions set, cleared and undone exactly; invalid values and keys rejected. The M4 report tests now compare cells without the new fields (`ReportCell.bare`).
  - Checked on screen (2026-12-17, German): the owner compared F1 with LF28 p.52; it matches (2,5; 377 / 193 / 570; the ×2 and not-counted markers; Block II exam points). The sidebar fix and sideways-scrolling grids were checked at 900 and 720 pt. Still manual: F2's markers, a popover assumption and ⌘Z, VoiceOver on the grid, keyboard-only, light mode and Increase Contrast, English.
  - Found on the live screen (owner): the page was wider than its column (the marker legend did not wrap), spilled over the sidebar and hid its background and icons. Fixed with a wrapping `DesignSystem/FlowLayout` (header figures, check counts, legend) and a sideways-scrolling grid when a section is too wide for the window.
  - Noted for M11: the German word for "projected" is "hochgerechnet" in visible text (Subjects legend, report) but "angenommen" in the existing VoiceOver strings.

### M10: Insights, notifications, login item
- **Model / effort:** Sonnet 5.5, high. Statistics and scheduling are well specified; needs careful tests.
- Insights (§8) with Swift Charts; eligibility and Spearman in Core.
- Local notification the evening before (scheduling, rescheduling on edits, removal on delete), authorization flow from onboarding/Settings. Check K-5 (ad-hoc signed app).
- **Done when:** below 8 exams only the "not enough data" state appears; with seeded data the sentence and split comparison match hand calculations; a test reminder fires at the set time.
- **Tests:** Spearman with ties against hand-computed values; threshold boundaries (7 vs. 8 exams; ρ = 0.199/0.2/0.4); eligibility rules (14-day rule, excluded, ungraded); notification scheduler produces the right dates incl. DST (pure part in Core).
- **As built (2026-12-17):**
  - Owner decision before coding: the sentence, the 8-exam threshold and the median split follow the subject filter (n = the dots on screen), so one subject often says "Not enough data yet (5 of 8 exams)".
  - No [Verify] item (V-01…V-17) touches M10. K-5 is a risk, not a V-item: see below.
  - Core `Insights/` (generic): `InsightsRules` (named constants: 8 exams, 14 days, |ρ| 0.2 / 0.4 as `Rational`), `InsightsEligibility.points` (graded on the scale, study target, not excluded, not cancelled; window start = moment of the previous non-cancelled study-target exam of the same subject, else `trackingStartedAt`, and it must be ≥ `trackingStartedAt`; exam day ≥ 14 calendar days after `trackingStartedAt`; x = attributed study time per §5.6, y = `scale.normalized`, so better is always up), `Spearman` (average ranks, doubled so they stay integers; **the words are decided by exact integer arithmetic on ρ² against the thresholds**, falling back to `Double` only if the products overflow `Int`; `rho` is for tests only: n = 10, Σd² = 132 is exactly 0.2 but the textbook formula in floating point gives 0.19999999999999996), `InsightsSummary` (`notEnoughData(count:needed:)` or a finding with strength, direction, n and `MedianSplit`: above the median vs. at or below, both counts and mean results). `GradeScale.numericValue(atNormalized:)` maps a mean back onto a numeric scale for display. Degenerate data (all hours or all results equal) reads as "No clear link"; a median split with an empty side is left out.
  - Core `Study/ReminderSchedule`: one reminder per exam that is a study target, not cancelled and ungraded, on the previous calendar day at the set time in the clock's calendar (DST-safe; a time that doesn't exist that day moves to the next valid one), none for an evening that has passed (no late reminders), soonest first, at most 60 (the system keeps 64). Fire components carry no time zone, so the trigger stays "19:00 local".
  - App `Features/Insights/InsightsView`: subject filter (only subjects with eligible exams), the §8 sentence with "(n = 12)", the median split ("More than the median study time (2 hrs, 45 min): average result 76 % (n = 6)"; on the scale with one decimal when one subject with a numeric scale is shown), a Swift Charts scatter (accent only as the points' fill, neutral axes; one subject: the profile's own grades on the axis, at most six; all subjects: 0–100 % with the not-comparable note), the fixed footnote, an eligibility note, and "Show as table" as the VoiceOver/keyboard alternative (each point also reads "subject, date: study time, result"). With no eligible exam the old empty state stays; with 1–7 the dots show under "Not enough data yet (n of 8 exams)." (no sentence, no number).
  - App `Services/ReminderService`: `ReminderAccess` (status, request with `.alert` only, open System Settings), `ReminderPresenter` (banner while Steady is in front), `ReminderService` (after data edits, the setting, the permission, a new day, time zone change, wake and becoming active: debounced 0.4 s, one pass at a time; adds or replaces `app.blankfold.steady.reminder.<exam id>` and removes stale ones; switching off, losing the permission, deleting, grading, cancelling or moving an exam all go through the same pass; nothing is touched until the data is `ready`). Text: title = subject, body "<exam title or kind> tomorrow" / "… tomorrow at 08:15"; no sound, no study time, no count (D-42, D-45). The permission is requested when the toggle is switched on (onboarding and Settings share `ReminderControls`); if macOS says no, a note and an "Open System Settings" button appear. No new entitlement.
  - 19 new strings in en + de. Tests: 350 in 38 suites (28 new): Spearman (perfect, ties by hand = 0.8721…, no spread, float noise, exactly 0.2 / below / above, exactly 0.4 / below / above, negative); eligibility (each exclusion, day 13 vs. 14 incl. calendar-day counting, window before tracking, same-subject windows, attribution incl. pins and moved exams); 7 vs. 8 exams; a seeded series against the hand calculation (ρ = 0.98802…, clear, median 4.5 h, means 0.75 / 0.2); median split; `numericValue`; the reminder plan (time and components, month/year boundary, skipped exams, passed evening, DST both ways, a non-existent time, another time zone, order and the 60 cap, move/grade/delete).
  - **K-5 passed (2026-12-18, macOS 27):** an ad-hoc signed, sandboxed copy under its own bundle ID, run from the `build` folder, showed the permission prompt, scheduled, and macOS delivered and presented the reminder at the set minute. A copy run from a temporary folder (`/private/tmp`, not registered as an app) is refused at once without a prompt, so test from a normal folder. Not checked from `/Applications` or on macOS 14.
  - Fixed after the owner's first try (2026-12-18): a refused permission request was swallowed, and macOS was only asked when the switch was flipped, so a reminder already switched on never asked. Now a failure is logged (error domain and code only) and shown under the switch (`NotificationAccess.unavailable`), and the service asks once per launch when the reminder is on but macOS was never asked. 1 more string.
  - R-UI-2 (owner, 2026-12-18): disclosures open from their text too. New `DisclosureRow`, used by "Show as table", "How this is calculated" and the setup's half-year dates.
  - Verified by rendering the view offscreen in the test copy (dark and light, made-up data of 12 graded exams): sentence, median split and chart as expected, accent only on the points. After the owner's run (2026-12-18): everything works. Not known to be checked: VoiceOver, Increase Contrast, German, narrow windows.
  - The build prints "appintentsmetadataprocessor … no AppIntents.framework dependency" (a build-tool note, also on the M9 baseline; not a compiler warning).

### M11: Localization, accessibility, polish
- **Model / effort:** Sonnet 5.5, medium. Broad but mechanical pass.
- Complete German strings, formatter audit, VoiceOver labels everywhere, keyboard shortcuts, empty states, error states (corrupt file, import failure), Reduce Motion.
- **Done when:** no missing keys in the String Catalog; a full walk-through works with VoiceOver; nothing in English shows in German mode.
- **Tests:** a test that fails on untranslated keys (parse the catalog); manual walk-throughs in both languages, light and dark.
- **As built (2026-12-18):**
  - Owner decisions before coding: build Settings › Data here (§4.3 and §7.3 specify it, no milestone had it); stored subject and half-year names follow the app language (§13); "Erase All Data" removes the data and all backups.
  - No [Verify] item (V-01…V-17) touches M11.
  - Data pane (`Features/Settings/DataPane.swift`, `DataActions.swift`): export (`Steady <date>.steady.json`), import (the file is checked first, then confirmation; one plain message per `DocumentProblem`, nothing changed), restore from any backup, show in Finder, erase. Import, restore and erase are off while a timer runs; pending edits are written before an import or restore; afterwards undo history, open editor sheets and the Settings profile draft are dropped (`AppModel.dataGeneration`). Erase (`Store.eraseAll`) removes the data, timer, set-aside files and backups, clears pending and shown reminders and opens onboarding; preferences and the login item stay.
  - Error states: `DataProblemView` replaces the pages for a corrupt, unsupported or unopenable data file (before, they read "No exams yet" under a notice) and offers the latest backup (§4.3).
  - Names: `Workspace.followLanguage` (Core) renames on load, import and restore, using the catalog's `lproj` tables.
  - Localization and VoiceOver: German "projected" is "hochgerechnet" everywhere; study times are spoken in full words; subject rows in the grid have a hint. Formatters audited: numbers and dates already go through them.
  - Keyboard shortcuts are unchanged (§7.4: ⌘N, ⌘T, ⌘,). Reduce Motion needs nothing: there are no custom animations. Empty states existed.
  - Catalog: `StringCatalogTests` and `AbiturBWStringTests` fail on a missing or untranslated en/de entry, mismatched placeholders, or German equal to English outside a short list. Keys missing from the catalog can't be seen by a test; checked once with a build using `SWIFT_EMIT_LOC_STRINGS=YES` (479 keys, then compared with the catalog). 38 keys added, 2 removed.
  - Checked by the owner (2026-12-19), all passed: Settings › Data (export, a refused import, import, restore, show in Finder, blocked while timing); both languages incl. stored names; light, dark, Increase Contrast; VoiceOver on study times and the subject hint; ⌘N, ⌘T, ⌘,; the corrupt-file page and restore; erase, then import from setup. Not reported: a VoiceOver walk-through of every screen, as the done-when asks.
  - Owner request (2026-12-19): the main window's toolbar has the popover's subject menu next to Start/Stop Timer (shared `Features/Timer/TimerSubjectPicker.swift`). Picking a subject sets what Start and ⌘T use (automatic until picked; reset when the data is replaced); while the timer runs it moves the timer, as in the popover. Help text "Choose a subject to start the timer." replaces the one pointing to the menu bar.
  - Same request: the popover's subject menu took two clicks while a main window was open (the popover then shows without activating Steady, and the click's activation, finishing just after, closed the menu). The popover now uses an AppKit pop-up that takes the first click and, if Steady hasn't finished activating, opens once it has (`AppActivation` follows the activation notifications, as `NSApp.isActive` is already true at that point). Checked by the owner.

### M12: Icon, release, privacy verification
- **Model / effort:** Sonnet 5.5, medium. Adapting Hush's release tooling.
- `Design/AppIcon.svg` (Blankfold geometry, orange accent), menu bar glyphs, `make-icons.sh`, DMG background, `release.sh` (adapted from Hush), README (install, verify, build), privacy run (§9.4).
- Website entry is a separate task in the website repo (accent, sheet colors, privacy lists from §9, download link).
- **Done when:** `release.sh` produces a DMG + .sha256; installing on a clean user account works with the documented steps; the privacy audit `--binary` passes; no network connections observed.
- **Tests:** release script checks (archs, no local paths, signature verify); manual install test.
- **As built (2026-12-19):**
  - Owner decisions before coding: the icon is an open ring with an orange "now" dot in the gap, on Hush's icon grid and dark background (chosen over rising bars and the Blankfold fold); the first release is **1.0.0**. "Menu bar glyphs" is one template image for the icon-only state (replaces the `clock` symbol); the running and paused marks stay text (§7.2).
  - No [Verify] item (V-01…V-17) touches M12.
  - `Design/AppIcon.svg` (accent #FF9A2D, D-41 dark), `MenuBarIcon.svg`, `DMGBackground.svg`/`.tiff`; `Scripts/make-icons.sh` renders them into the asset catalog (`AppIcon`, `MenuBarIcon`; results committed, so only changing art needs `librsvg`).
  - `Scripts/release.sh` (from Hush): runs the source audit and profile guard, clean universal Release build without `get-task-allow`, stripped, ad-hoc signature with Hardened Runtime and `Steady.entitlements`; fails on a bad signature, missing Hardened Runtime, any entitlement other than sandbox + user-selected files, local paths, a missing arch or a failed binary audit; then the Finder-styled DMG and `.sha256` in `build/release/`.
  - `privacy-audit.sh --binary` now checks what §9.2 asks: the same symbols as the source audit (it checked five of them), imported socket and name-lookup functions, linked network frameworks and URL literals. `test-scripts.sh` covers it with three tiny compiled programs (clean, socket, URL).
  - README: install, SHA-256 check, "Open Anyway", updating, data and uninstall, privacy, build, release.
  - Verified on macOS 27: `release.sh` produces `Steady-1.0.0.dmg` (x86_64 + arm64) and a checksum that `shasum -c` accepts; the binary audit passes; 361 tests in 42 suites. Privacy run (§9.4), partial: a copy of the release app under its own bundle ID ran for about 90 s on first launch (nothing clicked); `lsof` and `nettop` showed no sockets (both checked against a process that had one).
  - Not verified: install on a clean user account with the README steps (done-when); a privacy run over a real session, with timer, export/import and reminders; the DMG window, the app icon in Finder and the new glyph in the live menu bar; macOS 14. Publishing the GitHub release and the website entry are separate.

### Rename to Crest (after M12)
- **As built (2026-12-19):** product name Crest everywhere the user sees it (D-01): app, `Crest.app`, project and scheme, menu bar, About, onboarding, alerts, both languages, DMG name, volume and window, README, releases URL `https://github.com/blankfold/crest/releases/latest`. The "As built" notes above keep the old name, as written at the time. Verified: 361 tests in 42 suites, privacy audit, profile guard and script self-test pass; `release.sh` produces `Crest-1.0.0.dmg` and a matching `.sha256`; a Debug build of Crest under a test bundle ID read an invented Abitur data file written and first read by the pre-rename app, and left it unchanged. Not verified: the Finder window of the DMG and the renamed UI by eye; notifications, login item and an in-place replacement of an installed `Steady.app`; macOS 14 and 26. The GitHub repo is `Blankfold/crest` (renamed the same day) and stays public (owner).

### New logo (after the rename)
- **As built (2026-12-21):** the folded crest (two planes) from the owner's Figma file "Crest — Logo Design" replaces the open ring with the orange dot (M12) in `Design/AppIcon.svg`, `MenuBarIcon.svg` and `DMGBackground.svg`/`.tiff`; images regenerated with `Scripts/make-icons.sh`. Icon colors come from Figma (#191C1B, #FAFAF8, #E9B77D); the app's accent (D-41) is unchanged, and so is the menu bar behavior (icon-only state, template image). Released as 1.0.1. The website still shows the old logo.

---

## 12. Risks

| ID | Risk | Mitigation |
|---|---|---|
| K-1 | A rule is wrong and a student trusts a wrong projection. | Fixtures from the official Muster; every uncertain rule is a [Verify] constant; in-app note D-11; explanations cite rule IDs; owner asks the Oberstufenberater to confirm V-items. |
| K-2 | Data loss (bad write, bad import). | Atomic writes, backups before import, corrupt-file quarantine, export. |
| K-3 | Forgotten running timer inflates study time. | Heartbeat gap prompt, > 6 h prompt, editable sessions. |
| K-4 | Sandbox + ad-hoc signature does not launch or loses its container on update. | Checked in M0 with a Release build; fallback: sandbox off (like Hush) with the privacy audit as the only guard, recorded as a decision change. |
| K-5 | Local notifications unreliable for ad-hoc signed apps. | Checked in M10; fallback: hide the option and say so; becomes reliable with Developer ID. |
| K-6 | In-app language switch not fully honored. | Checked in M6; fallback: follow the system language and point to System Settings › Language & Region › Applications. |
| K-7 | Scope creep (Pomodoro, sync, iOS). | §2.3 non-goals; ask before adding anything. |
| K-8 | Rules change for later cohorts / G9. | Rule-set versioning (D-10, V-12). |

---

## 13. Open items
- [ ] V-01…V-17: check the consolidated AGVO on landesrecht-bw.de and ask the school's Oberstufenberater; update §6.4 and `Rules.swift` together.
- [ ] Cross-check the Anlage 2 test table (`AbiturBWRulesTests.anlage2`, generated from the R-14 formula) and the Anlage 3 table in `Rules.swift` against the printed AGVO annexes.
- [ ] Seminarkurs and BLL (not in §6): when the BLL comes from a Seminarkurs, may its two half-year courses also be entered as ordinary courses, and are they countable in Block I when the BLL is not counted? M3 takes the BLL only from the profile state; Seminarkurs enrollments are ordinary courses. **For setup decided (owner, 2026-12-16):** the Seminarkurs is offered only as the BLL, not as a course, so it can't count twice. The rule question stays open: ask the Oberstufenberater (it matters if a Seminarkurs isn't used as the BLL).
- [x] Language change and stored names (M11, owner, 2026-12-18): subject and half-year names that still equal a catalog name in some language follow the app language; other names stay.
- [ ] §5.4 mentions generic setup and report views for profiles without their own. No shipped profile needs them; M6 built no generic setup form.
- [ ] Trademark check for "Crest" (DPMA, EUIPO) before the website announces it.
- [x] Final accent values (M5): see D-41.
