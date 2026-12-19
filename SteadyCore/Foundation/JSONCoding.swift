import Foundation

/// The one JSON configuration for everything Steady stores or exports (PLAN D-23).
///
/// - Dates are ISO-8601 in UTC with milliseconds (`2027-03-28T01:30:00.000Z`). Reading also
///   accepts the form without fractional seconds.
/// - Keys are sorted and output is pretty-printed, so files diff cleanly and are stable.
public enum JSONCoding {
    public static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(date.formatted(fractionalStyle))
        }
        return encoder
    }

    /// Like `makeEncoder()` but without whitespace: for canonical bytes (profile state, hashing).
    public static func makeCompactEncoder() -> JSONEncoder {
        let encoder = makeEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }

    public static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            if let date = try? Date(string, strategy: fractionalStyle) { return date }
            if let date = try? Date(string, strategy: wholeSecondStyle) { return date }
            throw DecodingError.dataCorruptedError(
                in: container, debugDescription: "Not an ISO-8601 date: \(string)")
        }
        return decoder
    }

    private static let fractionalStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    private static let wholeSecondStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: false)
}
