import Foundation
import Testing

/// The app's side of the scene Home's decoded pictures (26 December 2026), which only the Mac builds: that they are let go when nobody
/// looks and got ready before Home asks. What letting go and decoding ahead do: `SceneCoastStoreTests`, `SceneFigureFramesTests`.
@Suite("Source: the scene Home's decoded pictures")
struct HomePictureMemoryGuardTests {

    private static func source(_ path: String) throws -> String {
        try String(contentsOf: RepositorySources.root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test("the coast's and his drawings both let go in the background and at a memory warning")
    func letGo() throws {
        for path in ["App/Home/Scene/HomeCoast.swift", "App/Home/Scene/DrawnHome.swift"] {
            let source: String = try Self.source(path)
            #expect(source.contains(/PictureMemory\.lettingGo \{ \w+\.keepOnlyLast\(\) \}/), "\(path)")
        }
        let memory: String = try Self.source("App/Home/Scene/PictureMemory.swift")
        for moment in ["didEnterBackgroundNotification", "didReceiveMemoryWarningNotification"] {
            #expect(memory.contains("UIApplication.\(moment)"), "\(moment)")
        }
    }

    /// Decoded where Home first asks, the coast held the launch up on the main thread for about a tenth of a second.
    @Test("the coast in Home's light is on its way before the root view has an app to draw")
    func decodedAhead() throws {
        let root: String = try Self.source("App/Root/AppRootView.swift")
        let ahead = try #require(root.range(of: "await HomeCoast.decodeAhead("))
        let shown = try #require(root.range(of: "environment = built\n"))
        #expect(ahead.lowerBound < shown.lowerBound)
    }
}
