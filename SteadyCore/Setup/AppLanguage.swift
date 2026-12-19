import Foundation

/// The languages Steady is available in (D-08). The raw value is the language code used in
/// the app's `AppleLanguages` default.
public enum AppLanguage: String, CaseIterable, Sendable, Identifiable {
    case english = "en"
    case german = "de"

    public var id: Self { self }

    /// The first supported language of `preferred` (codes like "de-CH"), else English.
    public init(preferred: [String]) {
        let match = preferred.lazy.compactMap { code in
            AppLanguage(rawValue: String(code.prefix { $0 != "-" && $0 != "_" }))
        }.first
        self = match ?? .english
    }

    /// The language's own name, as the language picker shows it in every language.
    public var nativeName: String {
        Locale(identifier: rawValue).localizedString(forLanguageCode: rawValue) ?? rawValue
    }
}
