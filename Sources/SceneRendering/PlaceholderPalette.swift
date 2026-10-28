import Foundation
import SceneEngine

/// 占位画面每个部件取哪个主题令牌（纯映射，测试直接断言）。配色不承载信息（规格 10.6）：
/// 天气靠符号、坡度靠角度、精神头靠姿态，单色模式下整张画只剩墨线一色照样读得出。
struct PlaceholderPalette: Sendable, Equatable {
    /// 天空渐变（天顶、地平线）；nil = 不填（单色）。
    let skyTop: SceneColor?
    let skyHorizon: SceneColor?
    /// The sky is washed for a weather; false for a blank sky (the paper above) and in monochrome.
    let paintsSky: Bool
    /// 坡面填色；nil = 不填（单色，或虚线坡面）。
    let groundFill: SceneColor?
    let line: SceneColor
    let lineOpacity: Double
    let projection: SceneColor
    let figure: SceneColor
    /// 珊瑚：背包，全画面唯一一处（规格 10.8）；nil = 线稿或单色，改画墨线。
    let accent: SceneColor?
    let held: SceneColor
    let weatherGlyph: SceneColor
    let spark: SceneColor
    let track: SceneColor

    init(theme: SceneTheme, parameters: SceneParameters, monochrome: Bool) {
        typealias Metrics = SceneTheme.Placeholder
        let sketch = parameters.sketch
        let weather = sketch.contains(.emptySky) ? nil : parameters.weather

        paintsSky = !monochrome && weather != nil
        if monochrome {
            skyTop = nil
            skyHorizon = nil
        } else {
            switch weather {
            case nil:
                skyTop = theme.paper
                skyHorizon = theme.paper
            case .clear:
                skyTop = theme.lavender
                skyHorizon = theme.apricot
            case .cloudy:
                skyTop = theme.mist
                skyHorizon = theme.apricot.mixed(with: theme.mist, by: Metrics.cloudyHorizonMist)
            case .rain:
                skyTop = theme.grayBlue.mixed(with: theme.mist, by: Metrics.rainZenithMist)
                skyHorizon = theme.mist
            }
        }

        if monochrome || sketch.contains(.dashedGround) {
            groundFill = nil
        } else if weather == .rain {
            // 「略沉」= 往暗处掺冷色：浅色套里灰蓝比沙暗，深色套里纸（夜色）比沙暗，取两者中更暗的那个。
            let shade = theme.grayBlue.relativeLuminance < theme.paper.relativeLuminance ? theme.grayBlue : theme.paper
            groundFill = theme.sand.mixed(with: shade, by: Metrics.rainGroundShade)
        } else {
            groundFill = theme.sand
        }

        line = theme.ink
        lineOpacity = sketch.contains(.dashedGround) ? Metrics.dashedGroundOpacity : 1
        projection = monochrome ? theme.ink : theme.ochre
        figure = theme.ink
        accent = monochrome || sketch.contains(.figureSketch) ? nil : theme.coral
        held = monochrome ? theme.ink : theme.ochre
        weatherGlyph = theme.ink
        spark = monochrome ? theme.ink : theme.ochre
        track = theme.ink
    }

    /// Whether anything in the picture is painted (D-UI-13): the sky's wash for the weather or the hill's under the line. A
    /// full sketch paints neither, only pencil: no weather to paint and a dashed ground (spec 10.6: no settlement yet, no sleep
    /// record, entitlement locked).
    var paintsWash: Bool {
        paintsSky || groundFill != nil
    }
}
