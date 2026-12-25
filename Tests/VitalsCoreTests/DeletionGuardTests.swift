import Foundation
import Testing

/// Delete All Data promises everything Longroad stored on the phone. The erasure (`DataErasureService`) clears the store, the App Group,
/// the Keychain items and the files. What the interface keeps in the app's own user defaults is outside its steps, so the app forgets
/// that itself, in the one function where every deletion ends (25 December 2026, D-UI-25).
@Suite("Source: what Delete All Data forgets by hand")
struct DeletionGuardTests {

    /// The text of one function of the app, from its name to the brace that closes it (four spaces in).
    static func body(of function: String, in path: String) throws -> Substring {
        let source = try String(contentsOf: RepositorySources.root.appendingPathComponent(path), encoding: .utf8)
        let start = try #require(source.range(of: "func " + function + "("), "\(path): \(function)")
        let end = try #require(source.range(of: "\n    }\n", range: start.upperBound..<source.endIndex), "\(path): \(function)")
        return source[start.upperBound..<end.lowerBound]
    }

    @Test("Every deletion ends in one reset: done, failed half way, or finished at a later launch")
    func everyDeletionEndsInTheReset() throws {
        let reset = "await resetAfterErasure()"
        let deletion = try Self.body(of: "deleteAllData", in: "App/AppEnvironment+DataRights.swift")
        let steps = try #require(deletion.range(of: "erasure.perform(.deleteAllData)"))
        #expect(deletion[steps.upperBound...].components(separatedBy: reset).count == 3, "once where a step threw, once where none did")
        #expect(try Self.body(of: "resumePendingErasure", in: "App/AppEnvironment+Entitlement.swift").contains(reset))
    }

    @Test("The reset forgets the widget card's close mark and the scene Home's hint")
    func theResetForgets() throws {
        let reset = try Self.body(of: "resetAfterErasure", in: "App/AppEnvironment.swift")
        #expect(reset.contains("\n        WidgetOffer.isClosed = false\n"))
        #expect(reset.contains("\n        SceneHome.touchHint = .new\n"))
    }

    /// The composition hands these defaults to the erasure for its record of a deletion that is not finished (`ErasureTombstone`), which
    /// goes with the last step. The debug screens read their launch arguments there and store nothing.
    @Test("Two files keep a flag in the app's own user defaults: a third is forgotten in the reset too, then named here")
    func nothingElseIsKeptThere() throws {
        var users: Set<String> = []
        for file in try RepositorySources.swiftFiles(in: ["App", "Widget", "Shared", "Sources"]) where !file.path.hasPrefix("App/Debug/") {
            for line in file.source.split(separator: "\n").map({ $0.trimmingCharacters(in: .whitespaces) }) where !line.hasPrefix("//") {
                let names: Bool = line.contains("UserDefaults.standard") || line.contains("UserDefaults = .standard")
                if names || line.lowercased().contains("defaults: .standard") { users.insert(file.path) }
            }
        }
        #expect(users.remove("App/AppEnvironment.swift") != nil, "the erasure's own record")
        #expect(users == ["App/Home/Scene/HomeStyle.swift", "App/Notebook/Hub/WidgetOfferCard.swift"], "\(users.sorted())")
    }
}
