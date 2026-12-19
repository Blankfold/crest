import Foundation

/// A type-safe UUID. The phantom `Tag` keeps a `SubjectID` from being used as an `AssessmentID`.
/// Encodes as the bare UUID string.
public struct Identifier<Tag>: Sendable, Hashable, Codable, CustomStringConvertible {
    public let rawValue: UUID

    public init(_ rawValue: UUID = UUID()) {
        self.rawValue = rawValue
    }

    public init(from decoder: any Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(UUID.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(rawValue)
    }

    public var description: String { rawValue.uuidString }
}

/// As a dictionary key, an identifier is the UUID string, so `[SubjectID: X]` encodes as a JSON
/// object instead of a flat `[key, value, …]` array.
extension Identifier: CodingKeyRepresentable {
    private struct Key: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    public var codingKey: any CodingKey { Key(stringValue: rawValue.uuidString) }

    public init?<T: CodingKey>(codingKey: T) {
        guard let uuid = UUID(uuidString: codingKey.stringValue) else { return nil }
        self.init(uuid)
    }
}

extension Identifier: Comparable {
    /// A stable total order (by UUID bytes), e.g. for deterministic tie-breaks and sorted output.
    public static func < (lhs: Identifier, rhs: Identifier) -> Bool {
        lhs.rawValue.uuidString < rhs.rawValue.uuidString
    }
}

public enum SubjectIDTag: Sendable {}
public enum TermIDTag: Sendable {}
public enum AssessmentIDTag: Sendable {}
public enum SessionIDTag: Sendable {}

public typealias SubjectID = Identifier<SubjectIDTag>
public typealias TermID = Identifier<TermIDTag>
public typealias AssessmentID = Identifier<AssessmentIDTag>
public typealias SessionID = Identifier<SessionIDTag>
