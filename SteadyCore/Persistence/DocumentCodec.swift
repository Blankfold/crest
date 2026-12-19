import Foundation

/// Why stored bytes are not a workspace this build can use.
public enum DocumentProblem: Error, Sendable, Equatable {
    /// Not JSON, not a Steady document, or it doesn't decode: treated as corrupt.
    case unreadable
    /// Written by a newer Steady. Left untouched.
    case schemaTooNew(found: Int, supported: Int)
    /// A grading profile (or rule set) this build doesn't know. Left untouched.
    case unknownProfile(profileID: String, rulesetVersion: String)
    /// A migration failed: a bug, not damage. Left untouched.
    case migrationFailed(fromVersion: Int)

    /// Corrupt files are moved aside; every other problem leaves the file where it is.
    public var isCorruption: Bool { self == .unreadable }
}

/// Reads and writes the workspace document: `steady.json`, backups and exports share it.
public struct DocumentCodec: Sendable {
    public let registry: ProfileRegistry

    public init(registry: ProfileRegistry) {
        self.registry = registry
    }

    /// The current-schema encoding (`JSONCoding`, sorted keys, pretty-printed).
    public func encode(_ workspace: Workspace) throws -> Data {
        try JSONCoding.makeEncoder().encode(workspace)
    }

    /// Bytes of any supported schema version → a current workspace of a known profile.
    public func decode(_ data: Data) throws(DocumentProblem) -> Workspace {
        guard let tree = try? JSONValue(data: data), let version = tree["schemaVersion"]?.intValue,
            version >= 1
        else { throw .unreadable }
        guard version <= Workspace.currentSchemaVersion else {
            throw .schemaTooNew(found: version, supported: Workspace.currentSchemaVersion)
        }
        let migrated: JSONValue
        do {
            migrated = try Migrations.migrate(tree)
        } catch {
            switch error {
            case .notADocument: throw .unreadable
            case .missingStep(let from), .stepFailed(let from): throw .migrationFailed(fromVersion: from)
            }
        }
        let workspace: Workspace
        do {
            let bytes = try JSONCoding.makeCompactEncoder().encode(migrated)
            workspace = try JSONCoding.makeDecoder().decode(Workspace.self, from: bytes)
        } catch {
            throw .unreadable
        }
        guard registry.profile(for: workspace.profile) != nil else {
            throw .unknownProfile(
                profileID: workspace.profile.profileID,
                rulesetVersion: workspace.profile.rulesetVersion)
        }
        return workspace
    }
}
