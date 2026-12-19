import Foundation

/// Which grading profile a workspace uses, plus that profile's private state (PLAN §5.2).
public struct ProfileSelection: Codable, Sendable, Hashable {
    /// Stable profile identifier, e.g. "de.bw.gymnasium".
    public var profileID: String
    /// The rule set within the profile, e.g. "ruleset-2028".
    public var rulesetVersion: String
    /// JSON owned and versioned by the profile; the core never looks inside.
    ///
    /// Stored embedded as a JSON object (readable in exports), not as an opaque blob. After a
    /// decode it holds canonical bytes (`JSONValue.canonicalData()`), so profiles should produce
    /// their state with `JSONCoding.makeCompactEncoder()` for exact round-trips.
    public var state: Data

    public init(profileID: String, rulesetVersion: String, state: Data) {
        self.profileID = profileID
        self.rulesetVersion = rulesetVersion
        self.state = state
    }

    private enum CodingKeys: String, CodingKey { case profileID, rulesetVersion, state }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        profileID = try c.decode(String.self, forKey: .profileID)
        rulesetVersion = try c.decode(String.self, forKey: .rulesetVersion)
        state = try c.decode(JSONValue.self, forKey: .state).canonicalData()
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(profileID, forKey: .profileID)
        try c.encode(rulesetVersion, forKey: .rulesetVersion)
        let tree: JSONValue
        do {
            tree = try JSONValue(data: state)
        } catch {
            throw EncodingError.invalidValue(
                state, .init(codingPath: c.codingPath + [CodingKeys.state],
                             debugDescription: "Profile state is not valid JSON"))
        }
        try c.encode(tree, forKey: .state)
    }
}
