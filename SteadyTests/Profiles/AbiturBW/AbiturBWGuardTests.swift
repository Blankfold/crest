import Foundation
import Testing
@testable import SteadyCore

/// "The guard script knows the AbiturBW identifiers" (PLAN M2): every key the profile stores
/// is caught by `Scripts/profile-guard.sh` when it appears in generic code.
@Suite struct AbiturBWGuardTests {
    /// Generic words that are deliberately not guarded.
    static let unguarded: Set<String> = [AbiturBWKeys.Kind.test, AbiturBWKeys.Kind.other, AbiturBWKeys.Tag.noAufgabenfeld]

    static var storedKeys: Set<String> {
        let profile = AbiturBWProfile()
        var keys = Set(AbiturBWKeys.Level.all + AbiturBWKeys.Kind.all)
        keys.formUnion(profile.subjectCatalog.map(\.key))
        keys.formUnion(profile.subjectCatalog.flatMap(\.tags))
        return keys.subtracting(unguarded)
    }

    static var repositoryRoot: URL {
        // SteadyTests/Profiles/AbiturBW/<this file>
        URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
    }

    @Test func guardCatchesEveryStoredKeyInGenericCode() async throws {
        try await withTemporaryDirectory { dir in
            let generic = dir.appending(path: "SteadyCore/Generic", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: generic, withIntermediateDirectories: true)
            for dirName in ["Steady", "SteadyTests"] {
                try FileManager.default.createDirectory(
                    at: dir.appending(path: dirName, directoryHint: .isDirectory), withIntermediateDirectories: true)
            }
            let keys = Self.storedKeys.sorted()
            for (index, key) in keys.enumerated() {
                try Data("let k = \"\(key)\"\n".utf8).write(to: generic.appending(path: "K\(index).swift"))
            }
            // A generic file that only uses unguarded words must pass.
            try Data("let a = \"test\", b = \"other\", c = \"none\"\n".utf8)
                .write(to: generic.appending(path: "Clean.swift"))

            let output = try runGuard(root: dir)
            for (index, key) in keys.enumerated() {
                #expect(output.contains("SteadyCore/Generic/K\(index).swift\n"), "guard misses \"\(key)\"")
            }
            #expect(!output.contains("Clean.swift"))
        }
    }

    private func runGuard(root: URL) throws -> String {
        let process = Process()
        process.executableURL = URL(filePath: "/bin/bash")
        process.arguments = [
            Self.repositoryRoot.appending(path: "Scripts/profile-guard.sh").path(percentEncoded: false),
            "--root", root.path(percentEncoded: false),
        ]
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}
