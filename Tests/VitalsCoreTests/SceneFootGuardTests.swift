import Foundation
import Testing

/// The card at the foot of the scene Home, as the picture counts on it and as the app lays it out. The picture never waits for a measure: its
/// road lies by a fixed foot (`SceneLayoutMetrics.FullScreen.footReach`), and what stands on the grass over the card by the card's measured
/// top (`HomeScenePage`). The two are one line on the screen. They were 8 pt apart from 26 to 29 December 2026: the app measured the footer
/// with the air it keeps over the card, and the first screen's "Tap the road, the sky or the person" was left out for want of 4 pt, while
/// `SceneNotebookHandleTests`, which count from the fixed foot, had room for it on every phone.
///
/// Read from the sources, because only the Mac builds the app; there `SampleDayTests` look for the line itself.
@Suite("Source: the foot the picture counts on is the one the app lays out")
struct SceneFootGuardTests {

    private static func source(_ path: String) throws -> String {
        try String(contentsOf: RepositorySources.root.appendingPathComponent(path), encoding: .utf8)
    }

    /// The one number after `words` in the file at `path`.
    private static func number(after words: String, in path: String) throws -> Double {
        let parts: [String] = try source(path).components(separatedBy: words)
        try #require(parts.count == 2, "\(path) says \"\(words)\" \(parts.count - 1) times")
        let digits: Substring = parts[1].prefix { $0.isNumber || $0 == "." }
        return try #require(Double(String(digits)), "\(path): no number after \"\(words)\"")
    }

    @Test("a button, the strip's paper round it and the air under it make up the fixed foot")
    func fixedFoot() throws {
        let button: Double = try Self.number(after: "static let buttonHeight: CGFloat = ", in: "Shared/Notebook/NotebookMetrics.swift")
        let paper: Double = try Self.number(after: "static let actionStripPadding: CGFloat = ", in: "App/Notebook/NotebookPiece.swift")
        let under: Double = try Self.number(after: ".padding(.bottom, ", in: "App/Notebook/PageFooter.swift")
        let foot: Double = try Self.number(after: "static let footReach: Double = ", in: "Sources/SceneRendering/SceneLayoutMetrics.swift")
        #expect(button + 2 * paper + under == foot)

        let into: Double = try Self.number(after: "max(bottomInset - ", in: "App/Home/Scene/HomeScenePage.swift")
        let overlap: Double = try Self.number(after: "static let footInsetOverlap: Double = ", in: "Sources/SceneRendering/SceneLayoutMetrics.swift")
        #expect(into == overlap)
    }

    @Test("the card is measured from its own upper edge, without the air its footer keeps over it")
    func measuredCard() throws {
        let footer: String = try Self.source("App/Notebook/PageFooter.swift")
        #expect(footer.contains(".padding(.top, NotebookMetrics.footerAir)"))
        let page: String = try Self.source("App/Home/Scene/HomeScenePage.swift")
        #expect(page.contains(/proxy\.size\.height - NotebookMetrics\.footerAir\n\s+\} action: \{ height in\n\s+if footHeight != height/))
    }
}
