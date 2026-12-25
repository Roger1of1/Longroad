import XCTest

/// Whether the scene Home's words keep off the figure, by DEBUG's marks of where his frames reach (`LaunchScenario.sceneMarksArguments`).
extension AppLaunch {

    /// The text column's least air over the figure's reach (`SceneTextColumn.figureClearance`, 8 pt), less a point for the frames'
    /// rounding.
    private static let figureClearance: CGFloat = 7

    /// Where the figure's frames reach, the highest zone first, each grown by the air the words keep. The column is measured on its first
    /// frame and moves into its scroll view on the next, so the page settles before anything is measured.
    static func figureZones(in app: XCUIApplication, _ name: String, file: StaticString = #filePath, line: UInt = #line) -> [CGRect] {
        let first = element(AccessibilityID.Scene.figureReach(0), in: app)
        XCTAssertTrue(first.waitForExistence(timeout: timeout), "\(name): the figure's reach is marked", file: file, line: line)
        settle()
        var zones: [CGRect] = []
        while true {
            let zone = element(AccessibilityID.Scene.figureReach(zones.count), in: app)
            guard zone.exists else { return zones }
            zones.append(zone.frame.insetBy(dx: -figureClearance, dy: -figureClearance))
        }
    }

    /// The words over the picture (`identifiers`, those that are there) keep off every one of the figure's `zones`, where they stand on
    /// it; where they scroll, the scroll view ends above him.
    static func expectWords(
        _ identifiers: [String] = [AccessibilityID.Scene.chromeLine], offTheFigure zones: [CGRect], _ name: String, in app: XCUIApplication,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertFalse(zones.isEmpty, "\(name): zones", file: file, line: line)
        let scroll = element(AccessibilityID.Scene.textScroll, in: app)
        if scroll.exists {
            let top: CGFloat = zones.map(\.minY).min() ?? .infinity
            XCTAssertLessThanOrEqual(
                scroll.frame.maxY, top, "\(name): the text's scroll view at \(scroll.frame) runs down onto the figure", file: file, line: line
            )
            return
        }
        XCTAssertTrue(element(AccessibilityID.Scene.chromeLine, in: app).exists, "\(name): the words", file: file, line: line)
        for identifier in identifiers {
            let words = element(identifier, in: app)
            guard words.exists else { continue }
            for zone in zones {
                XCTAssertFalse(
                    words.frame.intersects(zone), "\(name): \(identifier) at \(words.frame) meets the figure's reach at \(zone)",
                    file: file, line: line
                )
            }
        }
    }
}
