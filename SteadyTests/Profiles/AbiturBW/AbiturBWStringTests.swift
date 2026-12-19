import Foundation
import Testing

/// M11: the profile's German texts aren't English ones left over.
@Suite("Abitur BW strings (M11)")
struct AbiturBWStringTests {
    /// Terms and short names that are the same in both languages.
    private static let sameInBoth: Set<String> = [
        "Test", "Block I", "Block II", "Abitur", "Bio", "DG", "Geo", "LuT", "NwT", "×2",
    ]

    @Test func germanDiffersFromEnglish() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appending(path: "Steady/Resources/Localizable.xcstrings"))
        let catalog = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try #require(catalog["strings"] as? [String: [String: Any]])
        let keys = strings.keys.filter { $0.hasPrefix("abiturbw.") }
        #expect(!keys.isEmpty)
        for key in keys {
            let localizations = try #require(strings[key]?["localizations"] as? [String: [String: Any]])
            let english = (localizations["en"]?["stringUnit"] as? [String: String])?["value"]
            let german = (localizations["de"]?["stringUnit"] as? [String: String])?["value"]
            if let english, english == german {
                #expect(Self.sameInBoth.contains(english), "German equals English: \(key)")
            }
        }
    }
}
