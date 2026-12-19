import Foundation
import Testing
@testable import SteadyCore

@Suite struct JSONValueTests {
    @Test func parsesEveryKindAndKeepsIntegersApartFromBooleans() throws {
        let value = try JSONValue(data: Data(#"{"a":true,"b":1,"c":1.5,"d":"x","e":[null,0],"f":{}}"#.utf8))
        #expect(value == .object([
            "a": .bool(true), "b": .integer(1), "c": .double(1.5), "d": .string("x"),
            "e": .array([.null, .integer(0)]), "f": .object([:]),
        ]))
        #expect(value["b"]?.intValue == 1)
        #expect(value["a"]?.intValue == nil)
    }

    @Test func canonicalDataIsCompactAndSorted() throws {
        let value = try JSONValue(data: Data("{ \"b\" : 2,\n \"a\" : [1, 2] }".utf8))
        #expect(String(decoding: try value.canonicalData(), as: UTF8.self) == #"{"a":[1,2],"b":2}"#)
    }

    @Test func rejectsNonJSON() {
        #expect(throws: (any Error).self) { try JSONValue(data: Data("not json".utf8)) }
    }

    @Test func profileStateIsEmbeddedAsReadableJSON() throws {
        let selection = ProfileSelection(
            profileID: "p", rulesetVersion: "r", state: Data(#"{"stateVersion":1,"x":[1]}"#.utf8))
        let json = String(decoding: try JSONCoding.makeEncoder().encode(selection), as: UTF8.self)
        #expect(json.contains("\"stateVersion\" : 1"))
        #expect(!json.contains("eyJ"))   // not base64
        #expect(try JSONCoding.makeDecoder().decode(ProfileSelection.self, from: Data(json.utf8)) == selection)
    }

    @Test func invalidProfileStateFailsToEncode() {
        let selection = ProfileSelection(profileID: "p", rulesetVersion: "r", state: Data("nope".utf8))
        #expect(throws: EncodingError.self) { try JSONCoding.makeEncoder().encode(selection) }
    }

    @Test func identifierKeyedDictionariesAreJSONObjects() throws {
        let id = SubjectID()
        let data = try JSONCoding.makeCompactEncoder().encode([id: 3])
        #expect(String(decoding: data, as: UTF8.self) == "{\"\(id.rawValue.uuidString)\":3}")
        #expect(try JSONCoding.makeDecoder().decode([SubjectID: Int].self, from: data) == [id: 3])
    }
}
