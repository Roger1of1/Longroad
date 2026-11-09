import Foundation
import SceneEngine

extension SceneTheme {

    /// Every token mixed toward `other`'s by `fraction` (0 = this theme, 1 = `other`).
    func mixed(with other: SceneTheme, by fraction: Double) -> SceneTheme {
        SceneTheme(
            paper: paper.mixed(with: other.paper, by: fraction),
            apricot: apricot.mixed(with: other.apricot, by: fraction),
            lavender: lavender.mixed(with: other.lavender, by: fraction),
            mist: mist.mixed(with: other.mist, by: fraction),
            grayBlue: grayBlue.mixed(with: other.grayBlue, by: fraction),
            sand: sand.mixed(with: other.sand, by: fraction),
            ochre: ochre.mixed(with: other.ochre, by: fraction),
            coral: coral.mixed(with: other.coral, by: fraction),
            ink: ink.mixed(with: other.ink, by: fraction)
        )
    }

    /// The theme a picture is drawn in (UI decision D-UI-17, 9 November 2026). A painted picture (`paintsWash`, not monochrome)
    /// follows the time of day, not the appearance: the light theme by day, the dark one by night, mixed across the twilight by
    /// `SceneDaylight.inkShare`, so its lines, projection and focus track stay readable on the sky it is painted with. A full
    /// sketch (pencil on the page, nothing painted) and a monochrome picture (the Lock Screen, tinted widgets) keep the
    /// appearance's `theme`: they are drawn on the page, not in a painted light.
    static func picture(
        _ theme: SceneTheme, parameters: SceneParameters, monochrome: Bool, daylight: SceneDaylight
    ) -> SceneTheme {
        guard !monochrome, parameters.paintsWash else { return theme }
        let share: Double = daylight.inkShare
        if share <= 0 { return .light }
        if share >= 1 { return .dark }
        return SceneTheme.light.mixed(with: .dark, by: share)
    }
}
