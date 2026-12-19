/// The grading profiles this build knows (PLAN §5.4). Adding a profile adds one line to
/// `shipped`; this file and the app's `ProfileUIRegistry` are the only places outside a
/// profile's folder that may name it (`Scripts/profile-guard.sh`).
public struct ProfileRegistry: Sendable {
    /// The profiles that ship in the app.
    public static let shipped = ProfileRegistry(profiles: [
        AbiturBWProfile(),
    ])

    public let profiles: [any GradingProfile]

    /// Tests may build their own registry, e.g. with a test-only profile.
    /// Each (id, rule set) pair must be unique.
    public init(profiles: [any GradingProfile]) {
        let keys = profiles.map { "\($0.descriptor.id)|\($0.descriptor.rulesetVersion)" }
        precondition(Set(keys).count == keys.count, "Duplicate profile in registry")
        self.profiles = profiles
    }

    /// The profile a workspace was made with, or `nil` if this build doesn't know it.
    public func profile(for selection: ProfileSelection) -> (any GradingProfile)? {
        profiles.first { $0.matches(selection) }
    }
}
