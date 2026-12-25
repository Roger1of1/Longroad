import Foundation
import Testing

/// Delete All Data promises everything Longroad stored on the phone. The erasure (`DataErasureService`) clears the store, the App Group,
/// the Keychain items and the files, and a deletion that fails half way is finished at a later launch. What the interface keeps in the
/// app's own user defaults is outside its steps, beside the erasure's own record, so the app forgets that by hand (25 December 2026,
/// D-UI-25).
@Suite("Source: what Delete All Data forgets by hand")
struct DeletionGuardTests {

    /// The text of one function of the app, from its name to the brace that closes it (four spaces in).
    static func body(of function: String, in path: String) throws -> Substring {
        let source = try String(contentsOf: RepositorySources.root.appendingPathComponent(path), encoding: .utf8)
        let start = try #require(source.range(of: "func " + function + "("), "\(path): \(function)")
        let end = try #require(source.range(of: "\n    }\n", range: start.upperBound..<source.endIndex), "\(path): \(function)")
        return source[start.upperBound..<end.lowerBound]
    }

    @Test("The widget card's close mark goes before the first step, and again wherever a deletion ends")
    func forgetsTheWidgetCard() throws {
        let forgets = "WidgetOffer.isClosed = false"
        let deletion = try Self.body(of: "deleteAllData", in: "App/AppEnvironment+DataRights.swift")
        let mark = try #require(deletion.range(of: forgets), "a deletion that stops half way has forgotten it")
        let steps = try #require(deletion.range(of: "erasure.perform(.deleteAllData)"))
        #expect(mark.upperBound < steps.lowerBound)
        // It ends, done or not, in the reset to the first launch; so does one that is finished at a later launch.
        #expect(deletion[steps.upperBound...].contains("await resetAfterErasure()"))
        #expect(try Self.body(of: "resumePendingErasure", in: "App/AppEnvironment+Entitlement.swift").contains("await resetAfterErasure()"))
        #expect(try Self.body(of: "resetAfterErasure", in: "App/AppEnvironment.swift").contains(forgets))
    }
}
