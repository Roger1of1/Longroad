import SceneEngine
import SwiftUI
import Testing
@testable import SceneRendering

/// How the renderers draw the light of the time of day (UI decision D-UI-17, 9 November 2026): a painted picture follows the
/// time, not the appearance; a sketch and a monochrome picture keep the appearance's; by day nothing differs from the light
/// appearance's picture before. The light's hours are `SceneDaylightTests` (which also run on Linux).
@Suite("The picture's light in the renderers")
struct SceneDaylightRenderingTests {

    private static let night = SceneDaylight(minuteOfDay: 22 * 60)
    private static let sunset = SceneDaylight(minuteOfDay: 18 * 60)
    private static let dusk = SceneDaylight(minuteOfDay: 18 * 60 + 45)
    private static let painted = SceneSamples.parameters(weather: .clear)
    private static let sketch = SceneSamples.parameters(weather: nil, sketch: [.dashedGround, .emptySky, .figureSketch])

    @Test("A painted picture takes the time of day's theme in either appearance: the light by day, the dark by night")
    func paintedFollowsTheTime() {
        for appearance in [SceneTheme.light, .dark] {
            #expect(SceneTheme.picture(appearance, parameters: Self.painted, monochrome: false, daylight: .day) == .light)
            #expect(SceneTheme.picture(appearance, parameters: Self.painted, monochrome: false, daylight: Self.night) == .dark)
            let twilight = SceneTheme.picture(appearance, parameters: Self.painted, monochrome: false, daylight: Self.dusk)
            #expect(twilight != .light && twilight != .dark, "the lines are on their way to chalk at 18:45")
        }
    }

    @Test("A full sketch and a monochrome picture keep the appearance's theme at any hour")
    func sketchAndMonochromeKeepTheAppearance() {
        for appearance in [SceneTheme.light, .dark] {
            for light in [SceneDaylight.day, Self.night, Self.dusk] {
                #expect(SceneTheme.picture(appearance, parameters: Self.sketch, monochrome: false, daylight: light) == appearance)
                #expect(SceneTheme.picture(appearance, parameters: Self.painted, monochrome: true, daylight: light) == appearance)
            }
        }
    }

    @Test("By day the figure, the sun and the pencil are exactly the light appearance's; by night the pencil is the chalk")
    func dayIsThePaintingAsPainted() {
        #expect(WatercolorArt.Daylight.figure(.day, under: .clear) == .white)
        #expect(WatercolorArt.Daylight.sun(.day) == .white)
        #expect(WatercolorArt.Daylight.pencil(.day) == WatercolorArt.pencil(dark: false))
        #expect(WatercolorArt.Daylight.pencil(Self.night).hex == WatercolorArt.pencil(dark: true).hex)
        let moonlit = WatercolorArt.Daylight.figure(Self.night, under: .clear)
        #expect(moonlit.hex == WatercolorArt.Daylight.figureNight.hex)
        #expect(moonlit.relativeLuminance > 0.5, "a gentle cool light, not a silhouette")
    }

    /// Until 26 December 2026 the sun was yellow paint and its sunset light an orange over it. Its disc is bare paper now (D-UI-32), which the
    /// evening warms: laid over the sky's own glow it is still the lightest thing there.
    @Test("The twilight glow is muted under cloud and rain; the sunset sun is warm and lighter than the glow round it")
    func glowByWeather() {
        let clear: Double = WatercolorArt.Daylight.glowAmount(Self.sunset, under: .clear)
        let cloudy: Double = WatercolorArt.Daylight.glowAmount(Self.sunset, under: .cloudy)
        let rain: Double = WatercolorArt.Daylight.glowAmount(Self.sunset, under: .rain)
        #expect(clear == 1 && cloudy < clear && rain < cloudy && rain > 0)
        #expect(WatercolorArt.Daylight.glowAmount(.day, under: .clear) == 0)
        let sun = WatercolorArt.Daylight.sun(Self.sunset)
        #expect(sun.red == 1 && sun.green < 0.9 && sun.blue < 0.8)
        for glow in WatercolorArt.Daylight.duskGlow { #expect(sun.relativeLuminance > glow.relativeLuminance) }
        #expect(WatercolorArt.Daylight.glow(SceneDaylight(minuteOfDay: 6 * 60 + 15)) == WatercolorArt.Daylight.dawnGlow)
        #expect(WatercolorArt.Daylight.glow(Self.sunset) == WatercolorArt.Daylight.duskGlow)
    }

    @Test("The clouds and the rain are as painted by day and by night, and warm in the evening, more under a fair cloud than in the rain")
    func cloudsInTheGlow() {
        for weather in [Weather.cloudy, .rain] {
            #expect(WatercolorArt.Daylight.cloud(.day, under: weather) == .white)
            #expect(WatercolorArt.Daylight.cloud(Self.night, under: weather) == .white)
        }
        let fair: SceneColor = WatercolorArt.Daylight.cloud(Self.sunset, under: .cloudy)
        let rain: SceneColor = WatercolorArt.Daylight.cloud(Self.sunset, under: .rain)
        #expect(fair.red > fair.green && fair.green > fair.blue)
        #expect(rain.blue > fair.blue && rain.blue < 1)
    }

    @Test("The figure's light is none in a sketch and in monochrome, whatever the hour")
    @MainActor
    func figureLightOnlyInAPaintedPicture() {
        let sketchPalette = PlaceholderPalette(theme: .light, parameters: Self.sketch, monochrome: false)
        let monochromePalette = PlaceholderPalette(theme: .light, parameters: Self.painted, monochrome: true)
        let paintedPalette = PlaceholderPalette(theme: .light, parameters: Self.painted, monochrome: false)
        #expect(WatercolorSceneView.figureLight(parameters: Self.sketch, palette: sketchPalette, daylight: Self.night) == .white)
        #expect(WatercolorSceneView.figureLight(parameters: Self.painted, palette: monochromePalette, daylight: Self.night) == .white)
        #expect(WatercolorSceneView.figureLight(parameters: Self.painted, palette: paintedPalette, daylight: Self.night) != .white)
        #expect(WatercolorSceneView.figureLight(parameters: Self.painted, palette: paintedPalette, daylight: .day) == .white)
    }

    @Test("The context carries the light: the day by default, kept through Reduce Motion and the energy state")
    func contextCarriesTheLight() {
        #expect(SceneRenderContext.appScreen().daylight == .day)
        #expect(SceneRenderContext.widget(.systemSmall).daylight == .day)
        let evening = SceneRenderContext.appScreen(daylight: Self.dusk)
        #expect(evening.resolved(reduceMotion: true).daylight == Self.dusk)
        #expect(SceneRenderContext.widget(.systemMedium, daylight: Self.night).daylight == Self.night)
    }

    /// Until 26 December 2026 the moon had one file for both (D-UI-32: the coast's paint is pale on the night and would vanish on a card).
    @Test("The moon is in the package's art twice: pale paint for the night's sky, and paper left bare in a dab of blue for a light card")
    @MainActor
    func moonArt() throws {
        #expect(WatercolorArt.sceneArtNames.contains("moon"))
        #expect(WatercolorArt.isAvailable)
        let card = try #require(WatercolorArt.image("moon"))
        let night = try #require(WatercolorArt.image("moon", dark: true))
        #expect(card !== night, "the night's is a file of its own")
        // By the file, not by the picture: the cache may let go of one between two calls, and the same file then comes back as another object.
        #expect(WatercolorArt.url(for: "watercolor-sun-dark") == nil, "the sun has one: it never shines at night")
        #expect(WatercolorArt.image("sun", dark: true) != nil, "asked for at night it is that one")
    }

    @Test("The night's pencil reads on the night sky's colours, the day's on the day's")
    func pencilContrast() {
        let day: SceneColor = WatercolorArt.Daylight.pencil(.day)
        let night: SceneColor = WatercolorArt.Daylight.pencil(Self.night)
        for sky in [SceneTheme.light.lavender, SceneTheme.light.apricot] {
            #expect(day.contrastRatio(with: sky) >= 3)
        }
        for sky in [SceneTheme.dark.lavender, SceneTheme.dark.apricot] {
            #expect(night.contrastRatio(with: sky) >= 3)
        }
    }
}
