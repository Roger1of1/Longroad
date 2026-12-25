import XCTest

/// What the scene Home's suites read off its picture, by DEBUG's marks (`LaunchScenario.sceneMarksArguments`).
extension AppLaunch {

    /// The text column's least air over the figure's reach (`SceneTextColumn.figureClearance`, 8 pt), less a point for the frames'
    /// rounding.
    static let figureClearance: CGFloat = 7

    /// Where the figure's frames reach, the highest zone first, each grown by the air the words keep. Empty without the marks.
    static func figureZones(in app: XCUIApplication) -> [CGRect] {
        var zones: [CGRect] = []
        while true {
            let zone = element(AccessibilityID.Scene.figureReach(zones.count), in: app)
            guard zone.exists else { return zones }
            zones.append(zone.frame.insetBy(dx: -figureClearance, dy: -figureClearance))
        }
    }

    /// Fails for each of `words` (identifiers) that stands on the picture and meets the figure's reach; where the words scroll in a view
    /// of their own instead, that view must end above the figure. Failures are reported at the caller's line.
    static func assertWordsKeepOffTheFigure(
        _ words: [String], in app: XCUIApplication, _ name: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        let first = element(AccessibilityID.Scene.figureReach(0), in: app)
        XCTAssertTrue(first.waitForExistence(timeout: timeout), "\(name): the figure's reach is marked", file: file, line: line)
        // The column is measured on its first frame and moves into its scroll view on the next.
        settle()
        let zones: [CGRect] = figureZones(in: app)
        XCTAssertFalse(zones.isEmpty, "\(name): zones", file: file, line: line)
        let scroll = element(AccessibilityID.Scene.textScroll, in: app)
        if scroll.exists {
            let top: CGFloat = zones.map(\.minY).min() ?? .infinity
            XCTAssertLessThanOrEqual(
                scroll.frame.maxY, top, "\(name): the text's scroll view at \(scroll.frame) runs down onto the figure", file: file, line: line
            )
            return
        }
        for identifier in words {
            let one = element(identifier, in: app)
            guard one.exists else { continue }
            for zone in zones {
                XCTAssertFalse(
                    one.frame.intersects(zone), "\(name): \(identifier) at \(one.frame) meets the figure's reach at \(zone)",
                    file: file, line: line
                )
            }
        }
    }
}
