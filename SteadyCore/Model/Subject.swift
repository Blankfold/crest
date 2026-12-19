import Foundation

public struct Subject: Codable, Sendable, Hashable, Identifiable {
    public var id: SubjectID
    /// User-facing name, e.g. "Physics".
    public var name: String
    /// For the menu bar. Falls back to `name` when nil.
    public var shortName: String?
    /// Entry in the profile's subject catalog, if the subject came from it.
    public var catalogKey: String?
    public var isArchived: Bool

    public init(
        id: SubjectID = SubjectID(), name: String, shortName: String? = nil,
        catalogKey: String? = nil, isArchived: Bool = false
    ) {
        self.id = id
        self.name = name
        self.shortName = shortName
        self.catalogKey = catalogKey
        self.isArchived = isArchived
    }
}
