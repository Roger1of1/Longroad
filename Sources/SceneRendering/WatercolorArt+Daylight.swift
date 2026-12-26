import Foundation
import SceneEngine

extension WatercolorArt {

    /// How the watercolor picture is lit at a time of day (UI decision D-UI-17, 9 November 2026; the shares are
    /// `SceneDaylight`'s). The day is the art as painted; the night is the art's `-dark` files, which the dark appearance drew
    /// before, shown from the top of the sky down; the twilights warm the sky and the hill with a multiplied glow, the sun sinks
    /// a little and fades, and the moon (`watercolor-moon`) takes its place at night. Ruled values, tuned on the side-by-side
    /// renders of `tools/watercolor-art/render_sky_times.py` (docs/specs/ui-mocks/sky/), which copies them: change both together.
    /// Every colour is multiplied, so the watercolor's pooling and grain show through and nothing is brighter than the paint.
    enum Daylight {
        /// The evening glow over the sky, from the top of the picture to the horizon (the middle at `glowMiddleAt` of the way):
        /// a mauve zenith, a rose middle, an amber horizon.
        static let duskGlow: [SceneColor] = [
            SceneColor(red: 232 / 255, green: 214 / 255, blue: 230 / 255),
            SceneColor(red: 246 / 255, green: 208 / 255, blue: 196 / 255),
            SceneColor(red: 250 / 255, green: 200 / 255, blue: 148 / 255),
        ]
        /// The morning glow: cooler and paler, a lilac zenith, a pink middle, a peach horizon.
        static let dawnGlow: [SceneColor] = [
            SceneColor(red: 228 / 255, green: 220 / 255, blue: 238 / 255),
            SceneColor(red: 246 / 255, green: 218 / 255, blue: 218 / 255),
            SceneColor(red: 250 / 255, green: 216 / 255, blue: 184 / 255),
        ]
        static let glowMiddleAt: Double = 0.55
        /// The low sun's warmth on the hill, at `hillGlowShare` of the glow.
        static let hillGlow = SceneColor(red: 244 / 255, green: 210 / 255, blue: 170 / 255)
        static let hillGlowShare: Double = 0.6
        /// The sun at sunset (multiplied by the glow): its bare paper warms, and stays the lightest thing in the sky. The morning sun
        /// stays paler.
        static let sunsetSun = SceneColor(red: 1, green: 226 / 255, blue: 190 / 255)
        static let sunriseSun = SceneColor(red: 1, green: 236 / 255, blue: 210 / 255)
        /// The cloud and its rain in the glow, a little rosier than the light on them: white paint would stand cold in a warm sky.
        static let glowCloud = SceneColor(red: 252 / 255, green: 222 / 255, blue: 206 / 255)
        /// How far the sun sinks as it fades (a multiple of the layout's weather size, at `sun` 0): it sets and rises.
        static let sunDrop: CGFloat = 0.35
        /// The figure's light: a cool moonlight at night, a warm one in the glow (multiplied, so the painting keeps its colours).
        static let figureNight = SceneColor(red: 200 / 255, green: 206 / 255, blue: 222 / 255)
        static let figureGlow = SceneColor(red: 1, green: 234 / 255, blue: 212 / 255)

        /// How much of the twilight's glow a sky lets through: an overcast or rainy dusk is muted, as a real one is.
        static let cloudyGlowShare: Double = 0.75
        static let rainGlowShare: Double = 0.45

        /// The glow's colours at `light` (dawn or dusk).
        static func glow(_ light: SceneDaylight) -> [SceneColor] {
            light.isDawn ? dawnGlow : duskGlow
        }

        /// The glow's strength at `light` under `weather` (a blank sky lets it all through).
        static func glowAmount(_ light: SceneDaylight, under weather: Weather?) -> Double {
            switch weather {
            case .cloudy: light.glow * cloudyGlowShare
            case .rain: light.glow * rainGlowShare
            case .clear, nil: light.glow
            }
        }

        /// The sun's multiply at `light`: white by day, the twilight's sun as the glow grows.
        static func sun(_ light: SceneDaylight) -> SceneColor {
            SceneColor.white.mixed(with: light.isDawn ? sunriseSun : sunsetSun, by: light.glow)
        }

        /// The cloud's and the rain's multiply at `light` under `weather`: white by day and by night.
        static func cloud(_ light: SceneDaylight, under weather: Weather?) -> SceneColor {
            SceneColor.white.mixed(with: glowCloud, by: glowAmount(light, under: weather))
        }

        /// The figure's multiply at `light` under `weather`: white by day.
        static func figure(_ light: SceneDaylight, under weather: Weather?) -> SceneColor {
            let night: SceneColor = SceneColor.white.mixed(with: figureNight, by: light.night)
            let glow: SceneColor = SceneColor.white.mixed(with: figureGlow, by: glowAmount(light, under: weather))
            return SceneColor(red: night.red * glow.red, green: night.green * glow.green, blue: night.blue * glow.blue)
        }

        /// The hill's pencil at `light`: the day's warm near-black turning chalky with the night (`SceneDaylight.inkShare`).
        static func pencil(_ light: SceneDaylight) -> SceneColor {
            WatercolorArt.pencil(dark: false).mixed(with: WatercolorArt.pencil(dark: true), by: light.inkShare)
        }
    }
}

extension SceneColor {
    static let white = SceneColor(red: 1, green: 1, blue: 1)
}
