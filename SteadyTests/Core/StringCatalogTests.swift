import Foundation
import Testing

/// M11: every key of the String Catalog is translated into both languages, with the same
/// placeholders. (That every string in the code has a key is checked by an extraction build,
/// see PLAN M11 "As built".)
@Suite("String catalog (M11)")
struct StringCatalogTests {
    private static let languages = ["en", "de"]

    /// German texts that are rightly the same as the English: names, loanwords, pure symbols.
    private static func sameInBothIsFine(_ english: String) -> Bool {
        let words: Set<String> = ["Steady", "OK", "Optional", "Backups", "Version %@ (%@)"]
        let withoutPlaceholders = english.replacing(/%(\d+\$)?(lld|@)/, with: "")
        return words.contains(english) || !withoutPlaceholders.contains(where: \.isLetter)
    }

    /// Keys a grading profile names (`<profile>.…`); their loanwords are checked with the profile.
    private static func isProfileKey(_ key: String) -> Bool {
        key.wholeMatch(of: /(?!menubar\.)[a-z]+\.[A-Za-z0-9.\-]+/) != nil
    }

    private struct Unit {
        let state: String
        let value: String
    }

    private static func catalog() throws -> [String: [String: Any]] {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appending(path: "Steady/Resources/Localizable.xcstrings"))
        let catalog = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        return try #require(catalog["strings"] as? [String: [String: Any]])
    }

    /// The plain string of a localization, or one per plural form; `nil` if there is none.
    private static func units(_ localization: Any?) -> [String: Unit]? {
        guard let localization = localization as? [String: Any] else { return nil }
        func unit(_ any: Any?) -> Unit? {
            guard let stringUnit = (any as? [String: Any])?["stringUnit"] as? [String: String],
                let state = stringUnit["state"], let value = stringUnit["value"]
            else { return nil }
            return Unit(state: state, value: value)
        }
        if let plain = unit(localization) { return ["": plain] }
        guard let plural = (localization["variations"] as? [String: Any])?["plural"] as? [String: Any]
        else { return nil }
        let forms = plural.compactMapValues { unit($0) }
        return forms.count == plural.count && !forms.isEmpty ? forms : nil
    }

    /// The format specifiers in the order of the arguments they take ("%2$@" is the second).
    private static func placeholders(_ text: String) -> [String] {
        var next = 0
        return text.matches(of: /%(?:(\d+)\$)?(lld|@)/).map { match -> (Int, String) in
            next += 1
            return (match.1.flatMap { Int($0) } ?? next, String(match.2))
        }
        .sorted { $0.0 < $1.0 }
        .map(\.1)
    }

    @Test func everyKeyIsTranslatedIntoBothLanguages() throws {
        let strings = try Self.catalog()
        #expect(strings.count > 400)
        for (key, entry) in strings {
            let localizations = entry["localizations"] as? [String: Any] ?? [:]
            for language in Self.languages {
                let units = Self.units(localizations[language])
                #expect(units != nil, "\(language) missing: \(key)")
                for unit in (units ?? [:]).values {
                    #expect(unit.state == "translated", "\(language) not translated: \(key)")
                    #expect(!unit.value.trimmingCharacters(in: .whitespaces).isEmpty, "\(language) empty: \(key)")
                }
            }
        }
    }

    @Test func placeholdersMatchBetweenTheLanguages() throws {
        for (key, entry) in try Self.catalog() {
            let localizations = entry["localizations"] as? [String: Any] ?? [:]
            guard let english = Self.units(localizations["en"]), let german = Self.units(localizations["de"])
            else { continue }   // the test above reports it
            let expected = Set(english.values.map { Self.placeholders($0.value) })
            #expect(expected.count == 1, "en plural forms differ: \(key)")
            #expect(Set(german.values.map { Self.placeholders($0.value) }) == expected, "placeholders differ: \(key)")
        }
    }

    /// Guards against an English text copied into the German column.
    @Test func germanDiffersFromEnglish() throws {
        for (key, entry) in try Self.catalog() where !Self.isProfileKey(key) {
            let localizations = entry["localizations"] as? [String: Any] ?? [:]
            guard let english = Self.units(localizations["en"]), let german = Self.units(localizations["de"])
            else { continue }
            for (form, unit) in english where german[form]?.value == unit.value {
                #expect(Self.sameInBothIsFine(unit.value), "German equals English: \(key)")
            }
        }
    }
}
