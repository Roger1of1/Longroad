import SceneEngine

/// The ink of the Home Screen widgets' line in the sky (25 December 2026, D-UI-25): the two the scene Home writes in its sky with,
/// dark by day and chalk at night. No box and no veil behind the words: each holds more than 4.5:1 against every sky it stands on
/// (`tools/watercolor-art/render_widget_words.py check`, which copies the numbers: change both together).
///
/// It turns where the picture under it does, in the light picture (`SceneDrawnLightView`):
/// - over a painted sky with the art, in the middle of dusk and of dawn (`SceneDaylight.paintsNight`);
/// - over a sky without a weather, which is the page's paper, as that paper turns dark through dusk (`SceneDaylight.inkShare`);
/// - in a full sketch, pencil on the page with nothing painted, with the appearance.
///
/// Foundation only, so it is tested off the Mac.
public enum SceneLineInk: String, Sendable, CaseIterable {
    /// The day's dark ink.
    case ink
    /// The night's chalk.
    case chalk

    public init(parameters: SceneParameters, daylight: SceneDaylight, darkAppearance: Bool) {
        let chalk: Bool
        if parameters.weather != nil, !parameters.sketch.contains(.emptySky) {
            chalk = daylight.paintsNight
        } else if !parameters.sketch.contains(.dashedGround) {
            chalk = daylight.inkShare >= 0.5
        } else {
            chalk = darkAppearance
        }
        self = chalk ? .chalk : .ink
    }

    /// `0xRRGGBB`; under Increase Contrast one step deeper, or brighter.
    public func hex(increasedContrast: Bool) -> UInt32 {
        switch (self, increasedContrast) {
        case (.ink, false): 0x262C38
        case (.ink, true): 0x14171F
        case (.chalk, false): 0xF0EADF
        case (.chalk, true): 0xFFFBF2
        }
    }
}
