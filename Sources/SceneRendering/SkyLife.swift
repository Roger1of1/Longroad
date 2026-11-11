import Foundation

/// The living sky (picture 2, 11 November 2026): the slow motion of the painted sky's pieces, all procedural on the existing art.
/// - **The sun's rays breathe**: their length (the scale of the rays about the sun's middle) ±6 % over 6 s, and turn ±2° over 20 s.
///   The disc stays still; the art's rays start clear of it (`Art.sunDiscRadius`).
/// - **The clouds sway** about their own places, 6 pt either way over 40 s (the cloud of a cloudy sky) or 52 s (the rain's cloud, with
///   its rain), eased: they never leave the sun they half cover.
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

    /// A cloud sways about its own place, to the right and back: `cloudSway` points either way over `cloudySwayPeriod` (the cloudy
    /// sky's cloud) or `rainSwayPeriod` (the rain's cloud, with its rain), eased (a sine). It never leaves its place by more than
    /// that, so the cloud keeps half covering the sun where it is painted: the weather stays readable.
    static let cloudSway: Double = 6
    static let cloudySwayPeriod: Double = 40
    static let rainSwayPeriod: Double = 52

    /// How far a cloud has swayed from its place (points, positive to the right) after `elapsed`.
    static func cloud(elapsed: Double, period: Double) -> Double {
        guard period > 0 else { return 0 }
        return cloudSway * sin(2 * .pi * clean(elapsed) / period)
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
