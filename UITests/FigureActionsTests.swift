import XCTest

/// The figure's actions in the real app (DEBUG preview, 31 October 2026; the figure-animation handoff, backlog item 4): Home
/// launched with `-DVFigureClip <clip> -DVFigureAt <seconds>`, so its picture plays one clip and stops at a known moment, and a
/// screenshot of the whole screen and one of the picture are kept (`figure_<name>`, `figure_<name>_picture`;
/// `tools/mac-close-out.sh --ui-tests` brings them back to docs/ui-screenshots/). A seated pose, a gesture and a step: what Roger
/// looks at on his Mac round before he decides when actions play. Nothing about the drawing is asserted; the test fails only
/// when Home's picture does not come up. Three launches, about half a minute.
final class FigureActionsTests: XCTestCase {

    /// The clip, where it stops (seconds after it starts) and the screenshot's name.
    private struct Shot {
        let clip: String
        let at: Double
        let name: String
    }

    private static let shots: [Shot] = [
        // sit_down (1.8 s) chains to the held sit_idle: seated on the stone.
        Shot(clip: "sit_down", at: 3.4, name: "figure_sit_idle"),
        // scratch_head: the far hand on the crown, the eyes half closed (the stand-in attachment).
        Shot(clip: "scratch_head", at: 1.3, name: "figure_scratch_head"),
        // step_forward: mid-step, the back foot swinging through, the front foot planted where it stood.
        Shot(clip: "step_forward", at: 0.6, name: "figure_step_forward"),
    ]

    @MainActor
    func testActionsOnHome() {
        continueAfterFailure = true
        for shot in Self.shots {
            var scenario = LaunchScenario(.homeCalibrated, appearance: .light)
            scenario.extraArguments = ["-DVFigureClip", shot.clip, "-DVFigureAt", String(shot.at)]
            let app = AppLaunch.launch(scenario)
            let picture = AppLaunch.element(AccessibilityID.Scene.canvas, in: app)
            guard picture.waitForExistence(timeout: AppLaunch.timeout) else {
                XCTFail("\(shot.name): Home's picture did not come up")
                app.terminate()
                continue
            }
            // The clip starts with the picture's first frame and stops at `at`; a new walk (Home's parameters read after the
            // first frame) starts it again, so wait well past it.
            AppLaunch.settle(shot.at + 3)
            keep(app.screenshot(), named: shot.name)
            keep(picture.screenshot(), named: shot.name + "_picture")
            app.terminate()
        }
    }

    @MainActor
    private func keep(_ screenshot: XCUIScreenshot, named name: String) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
