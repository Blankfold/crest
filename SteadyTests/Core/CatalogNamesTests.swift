import Foundation
import Testing
@testable import SteadyCore

@Suite("Catalog names follow the language (M11)")
struct CatalogNamesTests {
    private let profile = TestGrades16Profile()

    /// "German" names: the English one with a suffix; both count as the catalog's.
    private func german(_ resource: LocalizedStringResource) -> CatalogName {
        let english = String(localized: resource)
        return CatalogName(current: english + " (de)", known: [english, english + " (de)"])
    }

    private func workspace() throws -> Workspace {
        var workspace = profile.makeWorkspace(trackingStartedAt: Date(timeIntervalSince1970: 0))
        let template = try #require(profile.subjectCatalog.first)
        let name = String(localized: template.name)
        workspace.subjects = [
            Subject(name: name, catalogKey: template.key),
            Subject(name: "My own name", catalogKey: template.key),
            Subject(name: name, catalogKey: nil),
            Subject(name: name, catalogKey: "no-such-entry"),
        ]
        return workspace
    }

    @Test func catalogNamesAreRenamedAndOwnNamesStay() throws {
        var w = try workspace()
        let english = w.subjects[0].name
        let termName = w.terms[0].name
        w.followLanguage(of: profile, names: german)
        #expect(w.subjects.map(\.name) == [english + " (de)", "My own name", english, english])
        #expect(w.terms[0].name == termName + " (de)")
    }

    @Test func renamingTwiceChangesNothingMore() throws {
        var once = try workspace()
        once.followLanguage(of: profile, names: german)
        var twice = once
        twice.followLanguage(of: profile, names: german)
        #expect(once == twice)
    }
}
