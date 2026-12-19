import SteadyCore
import SwiftUI

/// What a grading profile adds to the app's UI (PLAN §5.4 step 3): the report section's name
/// and its setup form. The report itself is generic (`ReportView`): the profile describes it
/// in its `QualificationReport` (M9).
protocol ProfileUI: Sendable {
    /// The `ProfileDescriptor.id` this UI belongs to.
    var profileID: String { get }
    /// The sidebar name of the profile's report section (e.g. the qualification's name).
    var reportTitle: LocalizedStringResource { get }
    /// SF Symbol for the report section.
    var reportSymbol: String { get }
    /// The setup form (courses, exam subjects, …), editing a draft workspace. The frame around
    /// it (scrolling, issues, buttons) is generic.
    @MainActor func setupView(workspace: Binding<Workspace>) -> AnyView
}
