import SteadyCore

/// The app-side counterpart of `ProfileRegistry` (PLAN §5.4 step 4): one line per profile
/// that has its own UI.
enum ProfileUIRegistry {
    static let shipped: [any ProfileUI] = [
        AbiturBWUI(),
    ]

    /// The UI for the workspace's profile, if it has one.
    static func ui(for selection: ProfileSelection?) -> (any ProfileUI)? {
        guard let selection else { return nil }
        return shipped.first { $0.profileID == selection.profileID }
    }
}
