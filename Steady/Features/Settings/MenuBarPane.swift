import SteadyCore
import SwiftUI

/// The menu bar label's mode (D-44): with the subject, or short.
struct MenuBarPane: View {
    @AppStorage(AppPreferences.menuBarShort) private var short = false

    var body: some View {
        Form {
            Picker("Label", selection: $short) {
                Text(verbatim: example(short: false)).tag(false)
                Text(verbatim: example(short: true)).tag(true)
            }
            .pickerStyle(.radioGroup)
            Text("While the timer runs, it shows the time instead: \(timerExample).")
                .font(SteadyFont.caption)
                .foregroundStyle(SteadyColor.textSecondary)
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func example(short: Bool) -> String {
        let name = String(localized: "Physics")
        return MenuBarLabel.exam(name: name, days: 4).text(short: short, strings: .current) ?? ""
    }

    private var timerExample: String {
        let name = short ? "" : String(localized: "Physics")
        return MenuBarLabel.timer(name: name, minutes: 42, isPaused: false).text(short: short, strings: .current) ?? ""
    }
}
