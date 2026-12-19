import SteadyCore
import SwiftUI

/// The Abitur Baden-Württemberg profile's UI (PLAN §5.4). Its report uses the generic
/// `ReportView` (M9).
struct AbiturBWUI: ProfileUI {
    let profileID = AbiturBWProfile.profileID
    let reportTitle = LocalizedStringResource("abiturbw.report.sectionTitle")
    let reportSymbol = "graduationcap"

    func setupView(workspace: Binding<Workspace>) -> AnyView {
        AnyView(AbiturBWSetupView(workspace: workspace))
    }
}
