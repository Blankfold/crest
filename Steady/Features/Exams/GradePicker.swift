import SteadyCore
import SwiftUI

/// A menu of the profile's grades, best first, plus "no grade". Quiet by design (D-42).
struct GradePicker: View {
    let label: LocalizedStringKey
    let scale: GradeScale
    @Binding var grade: GradeValue?

    var body: some View {
        Picker(label, selection: $grade) {
            Text("No grade").tag(GradeValue?.none)
            Divider()
            ForEach(Array(scale.values.reversed()), id: \.self) { value in
                Text(verbatim: scale.format(value, locale: .current)).tag(GradeValue?.some(value))
            }
        }
        .pickerStyle(.menu)
    }
}
