import Foundation

/// What the menu bar item shows (PLAN §7.2, D-44). Priority: running or paused timer, then the
/// next exam, then the icon alone.
public enum MenuBarLabel: Sendable, Hashable {
    case icon
    /// The next exam: its subject's menu bar name and the calendar days until it (0 = today).
    case exam(name: String, days: Int)
    /// The timer: studied minutes so far and its subject's menu bar name.
    case timer(name: String, minutes: Int, isPaused: Bool)

    /// Longest subject name shown; longer ones are cut and end in "…".
    public static let maximumNameLength = 12

    public init(workspace: Workspace?, timer: RunningTimer?, clock: some Clock) {
        let now = clock.now
        if let timer {
            let subject = workspace?.subjects.first { $0.id == timer.subjectID }
            self = .timer(
                name: subject.map(Self.name(of:)) ?? "", minutes: Int(timer.elapsed(at: now) / 60),
                isPaused: !timer.isRunning)
            return
        }
        guard let workspace,
            let (exam, subject) = Self.nextExam(workspace, clock: clock)
        else {
            self = .icon
            return
        }
        self = .exam(name: Self.name(of: subject), days: max(0, clock.calendarDays(until: exam.date)))
    }

    /// The first upcoming exam (as on the Upcoming page) whose subject exists.
    static func nextExam(_ workspace: Workspace, clock: some Clock) -> (Assessment, Subject)? {
        for week in ExamSchedule.upcoming(workspace, clock: clock) {
            for exam in week.exams {
                if let subject = workspace.subjects.first(where: { $0.id == exam.subjectID }) {
                    return (exam, subject)
                }
            }
        }
        return nil
    }

    /// The subject's short name if it has one, else its name; cut to `maximumNameLength`.
    public static func name(of subject: Subject) -> String {
        let short = subject.shortName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = (short?.isEmpty == false ? short : nil) ?? subject.name
        return truncated(name.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    static func truncated(_ name: String) -> String {
        guard name.count > maximumNameLength else { return name }
        let kept = name.prefix(maximumNameLength - 1).trimmingCharacters(in: .whitespaces)
        return kept + "…"
    }

    /// When the label changes next by itself, without a data edit: the next minute while the
    /// timer runs; the exam's drop-off or midnight while an exam shows; else never (`nil`).
    /// Day changes, wake and time zone changes are watched separately.
    public static func nextChange(workspace: Workspace?, timer: RunningTimer?, clock: some Clock) -> Date? {
        let now = clock.now
        if let timer {
            guard timer.isRunning else { return nil }
            let elapsed = timer.elapsed(at: now)
            let intoMinute = elapsed.truncatingRemainder(dividingBy: 60)
            return now.addingTimeInterval(60 - intoMinute)
        }
        guard let workspace, let (exam, _) = nextExam(workspace, clock: clock) else { return nil }
        let calendar = clock.calendar
        let dropOff = exam.examMoment(calendar: calendar).addingTimeInterval(1)
        let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? dropOff
        return min(dropOff, midnight)
    }
}

/// The words of the menu bar label in one language, taken from the string catalog by the app.
public struct MenuBarStrings: Sendable, Hashable {
    /// "today" / "heute"
    public var today: String
    /// "tomorrow" / "morgen"
    public var tomorrow: String
    /// Days from 2 on, with one `%lld`: "%lldd" / "%lld T".
    public var days: String
    /// Formats the day count (`%lld`) with this locale.
    public var locale: Locale

    public init(today: String, tomorrow: String, days: String, locale: Locale) {
        self.today = today
        self.tomorrow = tomorrow
        self.days = days
        self.locale = locale
    }
}

extension MenuBarLabel {
    /// Shown before a running timer's time (filled with the accent by the app, D-41).
    public static let runningMark = "●"
    /// Shown before a paused timer's time.
    public static let pausedMark = "❚❚"
    /// Between the subject and the countdown.
    public static let separator = " · "

    /// The label as text: `Physik · 4d`, `● 0:42 Physik`; in short mode `4d`, `● 0:42`
    /// (D-44). `nil` for the icon alone.
    public func text(short: Bool, strings: MenuBarStrings) -> String? {
        switch self {
        case .icon:
            return nil
        case .exam(let name, let days):
            let countdown = Self.countdown(days: days, strings: strings)
            return short || name.isEmpty ? countdown : name + Self.separator + countdown
        case .timer(let name, let minutes, let isPaused):
            let time = (isPaused ? Self.pausedMark : Self.runningMark) + " " + Self.hoursMinutes(minutes)
            return short || name.isEmpty ? time : time + " " + name
        }
    }

    /// "today", "tomorrow", "4d".
    public static func countdown(days: Int, strings: MenuBarStrings) -> String {
        switch days {
        case ...0: strings.today
        case 1: strings.tomorrow
        default: String(format: strings.days, locale: strings.locale, days)
        }
    }

    /// h:mm (PLAN §7.2), the same in English and German: 0:42, 12:05.
    public static func hoursMinutes(_ minutes: Int) -> String {
        let minutes = max(0, minutes)
        return String(format: "%ld:%02ld", minutes / 60, minutes % 60)
    }
}
