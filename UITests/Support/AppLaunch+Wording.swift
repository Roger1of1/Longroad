import XCTest

/// Wording sweeps shared by the build-variant suites (`FreeBuildTests`: no purchase wording; `PublicBuildTests`: no WHOOP): read
/// the whole accessibility tree of a screen once and fail on each word that must not appear in this build.
extension AppLaunch {

    /// One snapshot of the screen's accessibility tree: the labels, values and identifiers of every element on it.
    static func accessibilityTree(of app: XCUIApplication) -> String {
        app.debugDescription
    }

    /// Fails once for each of `words` found in `tree` (as given: lowercase the tree first for a case-insensitive sweep), naming
    /// the screen. Failures are reported at the caller's line.
    static func assertNoWords(
        _ words: [String], in tree: String, _ screen: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        for word in words {
            XCTAssertFalse(tree.contains(word), "\(screen): \"\(word)\" on screen", file: file, line: line)
        }
    }
}
