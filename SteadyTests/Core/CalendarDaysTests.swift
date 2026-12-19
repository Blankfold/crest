import Foundation
import Testing
@testable import SteadyCore

@Suite struct CalendarDaysTests {
    let berlin = Calendar.gregorian("Europe/Berlin")
    let newYork = Calendar.gregorian("America/New_York")

    @Test func sameDayIsZeroRegardlessOfTime() {
        #expect(berlin.calendarDays(from: berlin.date(2027, 5, 10, 0, 0), to: berlin.date(2027, 5, 10, 23, 59)) == 0)
        #expect(berlin.calendarDays(from: berlin.date(2027, 5, 10, 23, 59), to: berlin.date(2027, 5, 10, 0, 0)) == 0)
    }

    @Test func countsCalendarDaysNotTwentyFourHourBlocks() {
        // 90 minutes apart but on different days.
        #expect(berlin.calendarDays(from: berlin.date(2027, 5, 10, 23, 30), to: berlin.date(2027, 5, 11, 1, 0)) == 1)
        // Almost 24 hours apart but the next day only by one.
        #expect(berlin.calendarDays(from: berlin.date(2027, 5, 10, 0, 5), to: berlin.date(2027, 5, 11, 23, 55)) == 1)
        #expect(berlin.calendarDays(from: berlin.date(2027, 5, 10, 12), to: berlin.date(2027, 5, 14, 8)) == 4)
    }

    @Test func pastDatesAreNegative() {
        #expect(berlin.calendarDays(from: berlin.date(2027, 5, 10, 8), to: berlin.date(2027, 5, 7, 20)) == -3)
        #expect(berlin.calendarDays(from: berlin.date(2027, 5, 10, 0, 1), to: berlin.date(2027, 5, 9, 23, 59)) == -1)
    }

    @Test func monthYearAndLeapDayBoundaries() {
        #expect(berlin.calendarDays(from: berlin.date(2027, 12, 31, 23), to: berlin.date(2028, 1, 1, 1)) == 1)
        #expect(berlin.calendarDays(from: berlin.date(2028, 2, 28), to: berlin.date(2028, 3, 1)) == 2)   // 2028 is a leap year
        #expect(berlin.calendarDays(from: berlin.date(2027, 2, 28), to: berlin.date(2027, 3, 1)) == 1)
        #expect(berlin.calendarDays(from: berlin.date(2027, 1, 1), to: berlin.date(2028, 1, 1)) == 365)
    }

    // MARK: Daylight saving

    @Test func springForwardDayIsStillOneDay() {
        // Europe/Berlin, 2027-03-28: clocks jump 02:00 -> 03:00 (a 23-hour day).
        let before = berlin.date(2027, 3, 28, 0, 0)
        let after = berlin.date(2027, 3, 29, 0, 0)
        #expect(after.timeIntervalSince(before) == 23 * 3600)
        #expect(berlin.calendarDays(from: before, to: after) == 1)
        #expect(berlin.calendarDays(from: berlin.date(2027, 3, 27, 12), to: berlin.date(2027, 3, 29, 12)) == 2)
        // Within the short day nothing changes.
        #expect(berlin.calendarDays(from: berlin.date(2027, 3, 28, 0, 30), to: berlin.date(2027, 3, 28, 23, 30)) == 0)
    }

    @Test func fallBackDayIsStillOneDay() {
        // Europe/Berlin, 2027-10-31: clocks go 03:00 -> 02:00 (a 25-hour day).
        let before = berlin.date(2027, 10, 31, 0, 0)
        let after = berlin.date(2027, 11, 1, 0, 0)
        #expect(after.timeIntervalSince(before) == 25 * 3600)
        #expect(berlin.calendarDays(from: before, to: after) == 1)
        #expect(berlin.calendarDays(from: berlin.date(2027, 10, 30, 23, 0), to: berlin.date(2027, 11, 1, 0, 30)) == 2)
        #expect(berlin.calendarDays(from: berlin.date(2027, 10, 31, 0, 0), to: berlin.date(2027, 10, 31, 23, 59)) == 0)
    }

    @Test func usDaylightSavingDates() {
        // America/New_York: 2027-03-14 (spring forward), 2027-11-07 (fall back).
        #expect(newYork.calendarDays(from: newYork.date(2027, 3, 13, 22), to: newYork.date(2027, 3, 15, 1)) == 2)
        #expect(newYork.calendarDays(from: newYork.date(2027, 11, 6, 22), to: newYork.date(2027, 11, 8, 1)) == 2)
        #expect(newYork.calendarDays(from: newYork.date(2027, 11, 7, 0), to: newYork.date(2027, 11, 8, 0)) == 1)
    }

    @Test func daylightSavingAtMidnight() {
        // America/Sao_Paulo 2018-11-04: midnight did not exist (00:00 -> 01:00), so the day starts at 01:00.
        let saoPaulo = Calendar.gregorian("America/Sao_Paulo")
        #expect(saoPaulo.calendarDays(from: saoPaulo.date(2018, 11, 3, 23, 30), to: saoPaulo.date(2018, 11, 4, 3, 0)) == 1)
        #expect(saoPaulo.calendarDays(from: saoPaulo.date(2018, 11, 3, 12), to: saoPaulo.date(2018, 11, 5, 12)) == 2)
        #expect(saoPaulo.calendarDays(from: saoPaulo.date(2018, 11, 4, 1, 30), to: saoPaulo.date(2018, 11, 4, 23, 0)) == 0)
    }

    // MARK: Time zones

    @Test func theSameInstantsGiveDifferentDaysInDifferentZones() {
        // now = 2027-06-10 23:30 UTC; target = 2027-06-11 12:00 UTC.
        let utc = Calendar.gregorian("UTC")
        let now = utc.date(2027, 6, 10, 23, 30)
        let target = utc.date(2027, 6, 11, 12, 0)
        #expect(Calendar.gregorian("Europe/Berlin").calendarDays(from: now, to: target) == 0)   // 01:30 -> 14:00 on the 11th
        #expect(Calendar.gregorian("America/New_York").calendarDays(from: now, to: target) == 1) // 19:30 on the 10th -> 08:00 on the 11th
        #expect(Calendar.gregorian("UTC").calendarDays(from: now, to: target) == 1)
    }

    @Test func halfHourOffsetZone() {
        let utc = Calendar.gregorian("UTC")
        let kolkata = Calendar.gregorian("Asia/Kolkata")   // UTC+5:30
        let a = utc.date(2027, 6, 10, 18, 0)               // 23:30 on the 10th in Kolkata
        let b = utc.date(2027, 6, 10, 19, 0)               // 00:30 on the 11th in Kolkata
        #expect(kolkata.calendarDays(from: a, to: b) == 1)
        #expect(utc.calendarDays(from: a, to: b) == 0)
    }

    @Test func clockExtensionUsesItsOwnCalendarAndNow() {
        let utc = Calendar.gregorian("UTC")
        let now = utc.date(2027, 6, 10, 23, 30)
        let target = utc.date(2027, 6, 11, 12, 0)
        let berlin = FixedClock(now: now, timeZone: TimeZone(identifier: "Europe/Berlin")!)
        let newYork = FixedClock(now: now, timeZone: TimeZone(identifier: "America/New_York")!)
        #expect(berlin.calendarDays(until: target) == 0)
        #expect(newYork.calendarDays(until: target) == 1)
        #expect(berlin.timeZone.identifier == "Europe/Berlin")
    }

    @Test func systemClockIsUsable() {
        let clock = SystemClock()
        #expect(abs(clock.now.timeIntervalSinceNow) < 5)
        #expect(clock.calendarDays(until: clock.now) == 0)
    }
}
