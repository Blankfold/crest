import AppKit
import SteadyCore

/// The in-app language choice (D-08, R-UI-1): it sets the app's own `AppleLanguages` default,
/// which String Catalog lookup and formatters read at launch, so switching relaunches.
@MainActor
enum LanguageSwitch {
    /// The language this launch is running in.
    static var current: AppLanguage { AppLanguage(preferred: Bundle.main.preferredLocalizations) }

    /// A catalog name in the running language and in every language Steady has, so names
    /// saved in another one can be recognised.
    static func catalogName(_ resource: LocalizedStringResource) -> CatalogName {
        let all = AppLanguage.allCases.compactMap { language -> String? in
            guard let path = Bundle.main.path(forResource: language.rawValue, ofType: "lproj"),
                let bundle = Bundle(path: path)
            else { return nil }
            return bundle.localizedString(forKey: resource.key, value: nil, table: nil)
        }
        return CatalogName(current: String(localized: resource), known: Set(all))
    }

    static func save(_ language: AppLanguage) {
        UserDefaults.standard.set([language.rawValue], forKey: "AppleLanguages")
    }

    /// Starts a fresh instance and quits this one (which saves pending edits first).
    static func relaunch() async throws {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        _ = try await NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration)
        // Not `terminate` directly: from inside a task it would block the main queue, so the
        // save in `applicationShouldTerminate` could never run and the app would hang.
        NSApp.perform(#selector(NSApplication.terminate(_:)), with: nil, afterDelay: 0)
    }
}
