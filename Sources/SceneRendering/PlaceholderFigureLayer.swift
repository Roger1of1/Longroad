import SceneEngine
import SwiftUI

/// 占位小人层：把小人放到坡线上。组件里停在参数给的位置（条目切换时才跳）；app 满屏里走动段按
/// `TimelineView` 的时刻取 `Travel.position(at:)` 连续前移（Reduce Motion 时 `animatesLimbs` 已被关掉，不动）。
struct PlaceholderFigureLayer: View {
    let parameters: SceneParameters
    let animatesLimbs: Bool
    let travel: SceneFocusTimer.Travel?
    let layout: PlaceholderLayout
    let palette: PlaceholderPalette

    var body: some View {
        let style = PlaceholderFigureStyle(parameters: parameters, animatesLimbs: animatesLimbs)
        if animatesLimbs, layout.showsGround, let travel {
            // 一秒一格足够：一段走动的位移是几 pt 到十几 pt，按秒推进已是连续。
            TimelineView(.periodic(from: travel.interval.lowerBound, by: 1)) { timeline in
                placed(style, at: travel.position(at: timeline.date))
            }
        } else {
            placed(style, at: parameters.position)
        }
    }

    private func placed(_ style: PlaceholderFigureStyle, at position: Double) -> some View {
        let frame = layout.figureFrame(at: position)
        return PlaceholderFigure(style: style, palette: palette, size: frame.width)
            .frame(width: frame.width, height: frame.height)
            .sceneFigureAnchor()
            .position(x: frame.midX, y: frame.midY + style.bobOffset * frame.height)
    }
}
