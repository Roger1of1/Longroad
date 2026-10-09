import SceneEngine
import SwiftUI

/// 占位小人层：把小人放到坡线上。组件里停在参数给的位置、不动（条目切换时才跳）。
///
/// app 满屏（`drivesLimbClock` 为真，阶段 6 裁定 R-P6-6）由本层自己的时钟驱动：`TimelineView(.animation)` 按时刻取 `LimbClock` 的
/// 肢体相位，走动段另按 `Travel.position(at:)` 连续前移。Reduce Motion 时上下文已被关掉，不动。
struct PlaceholderFigureLayer: View {
    let parameters: SceneParameters
    let drivesLimbClock: Bool
    let travel: SceneFocusTimer.Travel?
    let layout: PlaceholderLayout
    let palette: PlaceholderPalette

    var body: some View {
        if drivesLimbClock {
            TimelineView(.animation(minimumInterval: SceneRenderingConstants.Animation.minimumFrameInterval)) { timeline in
                let phase = LimbClock.phase(at: timeline.date, posture: parameters.posture, spirit: parameters.spirit)
                placed(
                    PlaceholderFigureStyle(parameters: parameters, animatesLimbs: true, limbPhase: phase),
                    at: position(at: timeline.date)
                )
            }
        } else {
            placed(PlaceholderFigureStyle(parameters: parameters, animatesLimbs: false), at: parameters.position)
        }
    }

    /// 走动段沿坡线的连续位移（只在画坡线的尺寸族）；其余时刻停在参数给的位置。
    private func position(at date: Date) -> Double {
        guard layout.showsGround, let travel else { return parameters.position }
        return travel.position(at: date)
    }

    private func placed(_ style: PlaceholderFigureStyle, at position: Double) -> some View {
        let frame = layout.figureFrame(at: position)
        return PlaceholderFigure(style: style, palette: palette, size: frame.width)
            .frame(width: frame.width, height: frame.height)
            .sceneFigureAnchor()
            .position(x: frame.midX, y: frame.midY + style.bobOffset * frame.height)
    }
}
