import Foundation
import Testing
@testable import SteadyCore

/// The calendar page of the date field.
@Suite struct MonthWeeksTests {
    private func calendar(firstWeekday: Int) -> Calendar {
        var calendar = Calendar.gregorian("Europe/Berlin")
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    // 1 December 2026 is a Tuesday.
    @Test(arguments: [(2, 1), (1, 2)])
    func weeksStartOnTheFirstWeekday(firstWeekday: Int, leading: Int) {
        let calendar = calendar(firstWeekday: firstWeekday)
        let weeks = calendar.monthWeeks(containing: calendar.date(2026, 12, 16))
        #expect(weeks.count == 6 && weeks.allSatisfy { $0.count == 7 })
        let days = weeks.flatMap { $0 }
        #expect(days.prefix(leading).allSatisfy { $0 == nil })
        #expect(days[leading] == calendar.date(2026, 12, 1, 12))
        #expect(days.compactMap { $0 }.count == 31)
        #expect(days[leading + 30] == calendar.date(2026, 12, 31, 12))
    }

    @Test func everyDayOnceAcrossDaylightSaving() {
        let calendar = calendar(firstWeekday: 2)
        for (month, length) in [(3, 31), (10, 31), (2, 28)] {
            let days = calendar.monthWeeks(containing: calendar.date(2027, month, 1)).flatMap { $0 }.compactMap { $0 }
            #expect(days.map { calendar.component(.day, from: $0) } == Array(1...length))
            #expect(days.allSatisfy { calendar.component(.hour, from: $0) == 12 })
        }
    }
}
