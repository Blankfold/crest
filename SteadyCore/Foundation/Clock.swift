import Foundation

/// The source of "now", the calendar and the time zone (PLAN §4.2). Everything time-dependent
/// takes one of these, so countdowns, attribution and the timer are testable with a fake clock
/// and a fixed time zone.
///
/// Note: this deliberately shadows the standard library's `Clock` inside Steady's modules.
public protocol Clock: Sendable {
    var now: Date { get }
    /// The calendar used for all day arithmetic. Its `timeZone` is the clock's time zone.
    var calendar: Calendar { get }
}

extension Clock {
    public var timeZone: TimeZone { calendar.timeZone }
}

/// The real clock. Follows the user's current time zone, also when it changes while running.
public struct SystemClock: Clock {
    public init() {}

    public var now: Date { Date() }

    public var calendar: Calendar {
        var calendar = Calendar.autoupdatingCurrent
        calendar.timeZone = TimeZone.autoupdatingCurrent
        return calendar
    }
}
