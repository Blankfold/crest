/// Schema migrations of the stored workspace (PLAN D-23, §4.3).
///
/// A migration is a pure function on the stored JSON tree, `vN → vN+1`: the Swift types of
/// older schemas no longer exist, so migrations never decode into them. Each step is tested
/// with a stored fixture file of version N.
public enum Migrations {
    /// Changes a version-N document (its root object) into version N+1. Must not set
    /// `schemaVersion`; `migrate` does that.
    public typealias Step = @Sendable (inout [String: JSONValue]) throws -> Void

    /// `steps[n]` migrates version n to n+1. Empty while the schema is at version 1.
    public static let steps: [Int: Step] = [:]

    public enum Failure: Error, Sendable, Equatable {
        /// The document's root is not an object with an integer `schemaVersion`.
        case notADocument
        case missingStep(from: Int)
        case stepFailed(from: Int)
    }

    /// The document migrated from its own `schemaVersion` up to `target`. A document already at
    /// `target` comes back unchanged.
    public static func migrate(
        _ document: JSONValue, to target: Int = Workspace.currentSchemaVersion,
        steps: [Int: Step] = Migrations.steps
    ) throws(Failure) -> JSONValue {
        guard case .object(var root) = document, var version = root["schemaVersion"]?.intValue,
            version <= target
        else { throw .notADocument }
        while version < target {
            guard let step = steps[version] else { throw .missingStep(from: version) }
            do {
                try step(&root)
            } catch {
                throw .stepFailed(from: version)
            }
            version += 1
            root["schemaVersion"] = .integer(version)
        }
        return .object(root)
    }
}
