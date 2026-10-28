import SceneEngine
import Testing
@testable import SceneRendering

/// 占位配色：天空随天气、雨天坡面略沉、珊瑚只在完整彩色小人身上、单色只剩墨线（配色不承载信息，规格 10.6）。
@Suite("占位配色")
struct PlaceholderPaletteTests {

    private static func palette(
        weather: Weather? = .clear,
        sketch: SketchFlags = [],
        monochrome: Bool = false,
        theme: SceneTheme = .light
    ) -> PlaceholderPalette {
        PlaceholderPalette(theme: theme, parameters: SceneSamples.parameters(weather: weather, sketch: sketch), monochrome: monochrome)
    }

    @Test("晴：淡紫到杏；天空空白（线稿态或无天气）：一片纸色")
    func skyByWeather() {
        for theme in [SceneTheme.light, .dark] {
            let clear = Self.palette(theme: theme)
            #expect(clear.skyTop == theme.lavender && clear.skyHorizon == theme.apricot)
            for blank in [Self.palette(weather: nil, theme: theme), Self.palette(sketch: [.emptySky], theme: theme)] {
                #expect(blank.skyTop == theme.paper && blank.skyHorizon == theme.paper)
            }
            let skies = Weather.allCases.map { Self.palette(weather: $0, theme: theme).skyTop }
            #expect(Set(skies).count == Weather.allCases.count)
        }
    }

    @Test("雨天坡面略沉；虚线坡面不填色")
    func groundShading() throws {
        for theme in [SceneTheme.light, .dark] {
            let dry = try #require(Self.palette(theme: theme).groundFill)
            let wet = try #require(Self.palette(weather: .rain, theme: theme).groundFill)
            #expect(wet.relativeLuminance < dry.relativeLuminance)
            #expect(Self.palette(sketch: [.dashedGround], theme: theme).groundFill == nil)
            #expect(Self.palette(sketch: [.dashedGround], theme: theme).lineOpacity < 1)
        }
    }

    @Test("珊瑚只在完整的彩色小人身上；线稿与单色没有")
    func coralOnlyOnFigure() {
        #expect(Self.palette().accent == SceneTheme.light.coral)
        #expect(Self.palette(sketch: [.figureSketch]).accent == nil)
        #expect(Self.palette(monochrome: true).accent == nil)
    }

    @Test("Only a full sketch paints nothing: no weather to wash the sky and a dashed ground (Home draws it on the pad)")
    func fullSketchPaintsNoWash() {
        let fullSketch: SketchFlags = [.dashedGround, .emptySky, .figureSketch, .lockedBody]
        let unpainted: [SceneParameters] = [
            SceneSamples.parameters(weather: nil, sketch: fullSketch),
            SceneSamples.parameters(weather: .clear, sketch: fullSketch),
            SceneSamples.parameters(weather: nil, sketch: [.dashedGround]),
        ]
        for parameters in unpainted {
            #expect(!parameters.paintsWash)
        }
        let painted: [SceneParameters] = [
            SceneSamples.parameters(),
            SceneSamples.parameters(sketch: [.dashedGround]),
            SceneSamples.parameters(sketch: [.emptySky]),
            SceneSamples.parameters(sketch: [.figureSketch, .lockedBody]),
        ]
        for parameters in painted {
            #expect(parameters.paintsWash)
        }
        #expect(Self.palette(sketch: [.dashedGround]).paintsSky)
        #expect(!Self.palette(sketch: [.emptySky]).paintsSky)
        #expect(!Self.palette(weather: .rain, monochrome: true).paintsWash)
    }

    @Test("单色：不填天空与坡，所有线与符号都是墨线")
    func monochromeIsInkOnly() {
        for theme in [SceneTheme.light, .dark] {
            let mono = Self.palette(weather: .rain, monochrome: true, theme: theme)
            #expect(mono.skyTop == nil && mono.skyHorizon == nil && mono.groundFill == nil)
            for color in [mono.line, mono.projection, mono.figure, mono.held, mono.weatherGlyph, mono.spark, mono.track] {
                #expect(color == theme.ink)
            }
        }
    }
}
