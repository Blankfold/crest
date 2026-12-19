import Foundation

/// A grading period of the profile's term template (PLAN §5.2), e.g. "Term 1".
public struct Term: Codable, Sendable, Hashable, Identifiable {
    public var id: TermID
    /// Order within the profile's term template, starting at 1.
    public var index: Int
    public var name: String
    public var start: Date?
    public var end: Date?

    public init(
        id: TermID = TermID(), index: Int, name: String, start: Date? = nil, end: Date? = nil
    ) {
        self.id = id
        self.index = index
        self.name = name
        self.start = start
        self.end = end
    }
}
