import Foundation

extension Calendar {
    /// Number of calendar days from the day containing `from` to the day containing `to`,
    /// in this calendar's time zone. Positive if `to` is on a later day, 0 on the same day,
    /// negative if earlier.
    ///
    /// Counts days on the calendar, not 24-hour blocks: 23:00 → 00:30 the next day is 1,
    /// and a day with 23 or 25 hours (daylight saving) is still 1 (PLAN §7.2).
    public func calendarDays(from: Date, to: Date) -> Int {
        let start = startOfDay(for: from)
        let end = startOfDay(for: to)
        // Both are the first instant of their day, so the day component is exact.
        return dateComponents([.day], from: start, to: end).day ?? 0
    }
}

extension Calendar {
    /// Noon on the day containing `date`: how a day without a time of day is stored, so a
    /// later time zone change of up to 11 hours doesn't move it to another day.
    public func noon(of date: Date) -> Date {
        self.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
    }
}

extension Calendar {
    /// The month containing `date` as a calendar page: always six weeks of seven days, starting
    /// on `firstWeekday`, `nil` outside the month, each day at noon.
    public func monthWeeks(containing date: Date) -> [[Date?]] {
        guard let month = dateInterval(of: .month, for: date),
            let length = range(of: .day, in: .month, for: date)?.count
        else { return [] }
        let first = noon(of: month.start)
        let leading = (component(.weekday, from: first) - firstWeekday + 7) % 7
        var days: [Date?] = Array(repeating: nil, count: leading)
        // Counting from noon keeps every day on its date across daylight saving changes.
        days += (0..<length).map { self.date(byAdding: .day, value: $0, to: first) }
        days += Array(repeating: nil, count: 6 * 7 - days.count)
        return stride(from: 0, to: days.count, by: 7).map { Array(days[$0..<$0 + 7]) }
    }
}

extension Clock {
    /// Days from today until `date` (0 = today, 1 = tomorrow, negative = past).
    public func calendarDays(until date: Date) -> Int {
        calendar.calendarDays(from: now, to: date)
    }
}
