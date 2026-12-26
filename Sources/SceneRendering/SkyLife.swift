import Foundation

/// The living sky (picture 2, 11 November 2026): the slow motion of the painted sky's pieces, all procedural on the existing art.
/// - **The sun's light breathes**: a second coat of it, under the sun, comes and goes over 16 s, so the light round the disc grows fuller by
///   about a sixth and thins again. Nothing turns or changes its size, and the disc stays as it is (D-UI-32).
/// - **The clouds sway** about their own places, 6 pt either way over 40 s (the cloud of a cloudy sky) or 52 s (the rain's cloud, with
///   its rain), eased: they never leave the sun they stand before.
/// - **The rain falls**: its veil slides down by `rainStep` of the rain sheet's height every `rainPeriod`, as one copy fades out
///   at the bottom and the next fades in at the top.
/// - **The night's stars twinkle** softly: each of the moon's three stars dims to `starDimmest` of its opacity and back, each at
///   its own period; never a flash.
///
/// Every value is a function of `elapsed` seconds since the sky began and nothing else (seeded: fixed periods, depths and speeds, no
/// randomness), and is the sky as painted at `elapsed` 0: a still (a widget, Reduce Motion, critical heat) draws that rest phase.
/// Pure arithmetic, tested off the Mac (`SkyLifeTests`); `WatercolorBackdrop` draws it, on `SceneAnimationClock`, so it runs at the
/// picture's frame rate (30 frames a second at most, 15 under Low Power Mode or heat, none out of sight, under a sheet, or inactive).
enum SkyLife {

    // MARK: - The sun's light

    static let lightPeriod: Double = 16
    static let lightDepth: Double = 0.32

    /// How strong the second coat of the sun's light is at `elapsed`: none at rest, `lightDepth` half a period later, eased (a cosine).
    static func light(elapsed: Double) -> Double {
        lightDepth * (1 - cos(2 * .pi * clean(elapsed) / lightPeriod)) / 2
    }

    // MARK: - The clouds

    /// A cloud sways about its own place, to the right and back: `cloudSway` points either way over `cloudySwayPeriod` (the cloudy
    /// sky's cloud) or `rainSwayPeriod` (the rain's cloud, with its rain), eased (a sine). It never leaves its place by more than
    /// that, so the cloud keeps standing before a third of the sun: the weather stays readable.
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
    /// How far the veil slides in one period, as a share of the rain sheet's height.
    static let rainStep: Double = 0.2

    /// How far through a period the rain is at `elapsed`: 0 (the sheet as painted) up to, not including, 1.
    static func rainPhase(elapsed: Double) -> Double {
        let phase: Double = (clean(elapsed) / rainPeriod).truncatingRemainder(dividingBy: 1)
        return phase < 0 ? phase + 1 : phase
    }

    // MARK: - The stars

    /// The three stars of the moon's sheet, as shares of its width and height (`STARS` in `build_sky_pieces.py`), the radius of
    /// the disc that holds each one's paint (a share of the sheet's width), and how each twinkles: its period (s).
    static let stars: [(x: Double, y: Double, radius: Double, period: Double)] = [
        (0.243, 0.372, 0.035, 3.1), (0.393, 0.258, 0.029, 4.3), (0.735, 0.350, 0.025, 5.2),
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
}
