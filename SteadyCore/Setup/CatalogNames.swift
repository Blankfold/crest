import Foundation

/// A catalog entry's name: in the running language, and in every language it exists in.
public struct CatalogName: Sendable, Equatable {
    public let current: String
    public let known: Set<String>

    public init(current: String, known: Set<String>) {
        self.current = current
        self.known = known
    }

    /// `saved` in the running language if it is this name in any language, else unchanged.
    func following(_ saved: String) -> String {
        known.contains(saved) ? current : saved
    }
}

extension Workspace {
    /// Subject and half-year names are saved as text at setup (§13). Those still equal to the
    /// profile's catalog name in some language are renamed to the running language; any other
    /// name is the user's own and stays.
    public mutating func followLanguage(
        of profile: any GradingProfile, names: (LocalizedStringResource) -> CatalogName
    ) {
        let catalog = Dictionary(
            profile.subjectCatalog.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        for index in subjects.indices {
            guard let template = subjects[index].catalogKey.flatMap({ catalog[$0] }) else { continue }
            subjects[index].name = names(template.name).following(subjects[index].name)
            if let short = subjects[index].shortName, let resource = template.shortName {
                subjects[index].shortName = names(resource).following(short)
            }
        }
        for index in terms.indices {
            guard let entry = profile.termTemplate.terms.first(where: { $0.index == terms[index].index })
            else { continue }
            terms[index].name = names(entry.name).following(terms[index].name)
        }
    }
}
