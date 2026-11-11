import Foundation

/// The living sky (picture 2, 11 November 2026): the slow motion of the painted sky's pieces, all procedural on the existing art.
/// - **The sun's rays breathe**: their length (the scale of the rays about the sun's middle) ±6 % over 6 s, and turn ±2° over 20 s.
///   The disc stays still; the art's rays start clear of it (`Art.sunDiscRadius`).
/// - **The clouds drift** to the right at 1.0 to 1.4 pt/s (the cloud of a cloudy sky 1.4, the rain's cloud 1.0, with its rain), and
///   wrap softly: a cloud that reaches the edge of the wash fades out as it goes and comes in from the other edge, fading in.
/// - **The rain falls**: each stroke slides down by `rainStep` of the rain sheet's height every `rainPeriod`, as one copy fades out
///   at the bottom and the next fades in at the top.
/// - **The night's stars twinkle** softly: each of the moon's three stars dims to `starDimmest` of its opacity and back, each at
///   its own period; never a flash.
///
/// Every value is a function of `elapsed` seconds since the sky began and nothing else (seeded: fixed periods, depths and speeds, no
/// randomness), and is the sky as painted at `elapsed` 0: a still (a widget, Reduce Motion, critical heat) draws that rest phase.
/// Pure arithmetic, tested off the Mac (`SkyLifeTests`); `WatercolorBackdrop` draws it, on `SceneAnimationClock`, so it runs at the
/// picture's frame rate (30 frames a second at most, 15 under Low Power Mode or heat, none out of sight, under a sheet, or inactive).
enum SkyLife {

    // MARK: - The sun's rays

    static let rayBreathPeriod: Double = 6
    static let rayBreath: Double = 0.06
    static let rayTurnPeriod: Double = 20
    static let rayTurnDegrees: Double = 2

    /// The rays' scale (about 1) and turn (degrees) at `elapsed`.
    static func rays(elapsed: Double) -> (scale: Double, degrees: Double) {
        let t: Double = clean(elapsed)
        return (1 + rayBreath * sin(2 * .pi * t / rayBreathPeriod), rayTurnDegrees * sin(2 * .pi * t / rayTurnPeriod))
    }

    /// Where the sun's disc ends and its rays begin, as a share of the sheet's width from the middle: the disc's paint ends at 0.19
    /// plus its ragged edge and pencil, the rays start at 0.26 (`build_scene_art.py`'s `paint_sun`). The sun is drawn as the same
    /// image twice, once inside this radius and once outside it; the illustrator's own sun (disc and rays as two layers) replaces it.
    static let sunDiscCut: Double = 0.245

    // MARK: - The clouds

    /// A cloud's speed (points a second) in a cloudy sky and in the rain.
    static let cloudySpeed: Double = 1.4
    static let rainSpeed: Double = 1.0
    /// The share of a cloud's width over which it fades at the wash's edge.
    static let cloudFade: Double = 0.6

    /// Where a cloud at `restCenter` (x, points) of width `width` has drifted to after `elapsed`, in a frame `frameWidth` wide: how far
    /// it has moved from its rest place, and how much of it shows (0 to 1). The cloud's path runs from just outside the left edge
    /// to just outside the right one and wraps; at both ends it has faded out, so the wrap is never seen.
    static func cloud(
        elapsed: Double, speed: Double, restCenter: Double, width: Double, frameWidth: Double
    ) -> (dx: Double, opacity: Double) {
        let span: Double = frameWidth + width
        guard span > 0, width > 0, restCenter.isFinite else { return (0, 1) }
        let start: Double = restCenter + width / 2
        var along: Double = (start + speed * clean(elapsed)).truncatingRemainder(dividingBy: span)
        if along < 0 { along += span }
        let fade: Double = width * cloudFade
        let opacity: Double = smooth(along / fade) * smooth((span - along) / fade)
        return (along - start, opacity)
    }

    // MARK: - The rain

    static let rainPeriod: Double = 1.2
    /// How far a stroke slides in one period, as a share of the rain sheet's height.
    static let rainStep: Double = 0.2

    /// How far through a period the rain is at `elapsed`: 0 (the sheet as painted) up to, not including, 1.
    static func rainPhase(elapsed: Double) -> Double {
        let phase: Double = (clean(elapsed) / rainPeriod).truncatingRemainder(dividingBy: 1)
        return phase < 0 ? phase + 1 : phase
    }

    // MARK: - The stars

    /// The three stars of the moon's sheet, as shares of its width and height (`build_scene_art.py`'s `paint_moon`), the radius of
    /// the disc that holds each one's paint (a share of the sheet's width), and how each twinkles: its period (s).
    static let stars: [(x: Double, y: Double, radius: Double, period: Double)] = [
        (0.17, 0.42, 0.055, 3.1), (0.30, 0.76, 0.045, 4.3), (0.10, 0.66, 0.040, 5.2),
    ]
    /// The least a star shines, as a share of its painted opacity.
    static let starDimmest: Double = 0.55

    /// A star's opacity at `elapsed`: 1 at rest, dimming and brightening smoothly (the square of a sine: no sharp turn anywhere).
    static func starOpacity(_ index: Int, elapsed: Double) -> Double {
        guard stars.indices.contains(index) else { return 1 }
        let s: Double = sin(.pi * clean(elapsed) / stars[index].period)
        return 1 - (1 - starDimmest) * s * s
    }

    // MARK: - Helpers

    /// Time as the functions read it: finite and not before the start.
    private static func clean(_ elapsed: Double) -> Double { elapsed.isFinite ? max(elapsed, 0) : 0 }

    /// 0 at 0 and below, 1 at 1 and above, eased.
    private static func smooth(_ x: Double) -> Double {
        let t: Double = min(max(x, 0), 1)
        return t * t * (3 - 2 * t)
    }
}
