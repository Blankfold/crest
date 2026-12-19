import Foundation
@testable import SteadyCore

/// A clock frozen at one instant, in one calendar/time zone. Make a new one to "advance".
struct FixedClock: Clock {
    var now: Date
    var calendar: Calendar

    init(now: Date, timeZone: TimeZone) {
        self.now = now
        self.calendar = Calendar.gregorian(in: timeZone)
    }
}

extension Calendar {
    /// A Gregorian calendar with a fixed time zone and locale, independent of the machine's settings.
    static func gregorian(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }

    static func gregorian(_ identifier: String) -> Calendar {
        gregorian(in: TimeZone(identifier: identifier)!)
    }

    /// A date from local components in this calendar's time zone.
    func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        let components = DateComponents(
            calendar: self, timeZone: timeZone, year: year, month: month, day: day,
            hour: hour, minute: minute)
        return date(from: components)!
    }
}

/// Deterministic random numbers (SplitMix64) so property tests are reproducible.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Runs `body` with a fresh, empty directory that is removed afterwards.
func withTemporaryDirectory(_ body: (URL) async throws -> Void) async throws {
    let url = FileManager.default.temporaryDirectory
        .appending(path: "SteadyTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: url) }
    try await body(url)
}

/// Test bundle resources (fixtures).
enum Fixtures {
    private final class BundleToken {}

    static func data(_ name: String, extension ext: String = "json") throws -> Data {
        let bundle = Bundle(for: BundleToken.self)
        guard let url = bundle.url(forResource: name, withExtension: ext) else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Data(contentsOf: url)
    }
}
