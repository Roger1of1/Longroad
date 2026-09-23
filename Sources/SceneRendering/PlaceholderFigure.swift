import SwiftUI

/// 占位小人本体（**占位**，见 `PlaceholderFigureStyle` 的表）：姿态符号 + 背包 + 手里的书 + 拄杖 + 高光星，
/// 整体按体型与精神头倾斜、缩放，线稿态淡、上半身描完、下半身只留淡稿（脚仍踩在坡线上）。
/// 姿态符号贴外框底边（`alignment: .bottom`）：宽于高的符号不上下居中，脚底就是外框底边、即坡线上的 u 处。
struct PlaceholderFigure: View {
    let style: PlaceholderFigureStyle
    let palette: PlaceholderPalette
    let size: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            backpack
            Image(systemName: style.symbolName)
                .resizable()
                .scaledToFit()
                .foregroundStyle(palette.figure.color)
                .frame(width: size, height: size, alignment: .bottom)
                .scaleEffect(x: style.widthScale, y: style.heightScale, anchor: .bottom)
            if let held = style.heldSymbolName {
                glyph(held, side: size * 0.26, color: palette.held.color)
                    .position(point(style.anchors.held))
            }
            if style.showsCane {
                cane
            }
            glyph(SceneTheme.Placeholder.sparkSymbol, side: size * SceneTheme.Placeholder.sparkFraction, color: palette.spark.color)
                .opacity(style.sparkOpacity)
                .position(point(style.anchors.spark))
        }
        .frame(width: size, height: size)
        .scaleEffect(style.breathScale, anchor: .bottom)
        .rotationEffect(.degrees(style.leanDegrees), anchor: .bottom)
        .mask { sketchMask }
        .opacity(style.layerOpacity)
    }

    /// 背包在身后（符号朝右，背在左侧）；线稿与单色时改画墨线、减淡。
    private var backpack: some View {
        let side = size * SceneTheme.Placeholder.backpackBaseFraction * style.backpackScale
        let color = palette.accent?.color ?? palette.figure.color.opacity(SceneTheme.Placeholder.backpackInkOpacity)
        return glyph(SceneTheme.Placeholder.backpackSymbol, side: side, color: color)
            .position(point(style.anchors.backpack))
    }

    /// 身前一根细杖：从手的高度斜到地面。
    private var cane: some View {
        Path { path in
            path.move(to: point(style.anchors.caneTop))
            path.addLine(to: point(style.anchors.caneBottom))
        }
        .stroke(palette.figure.color, style: StrokeStyle(lineWidth: max(SceneTheme.sketchStrokeWidth, size * 0.035), lineCap: .round))
    }

    /// 线稿态「描完一半」：自上而下描完一半，再往下渐淡到淡稿（不淡到没有，脚踩在坡线上）；非线稿全显。
    @ViewBuilder
    private var sketchMask: some View {
        if style.isSketch {
            let reveal = SceneTheme.Placeholder.sketchRevealFraction
            let lower = Color.black.opacity(SceneTheme.Placeholder.sketchLowerOpacity)
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black, location: reveal),
                    .init(color: lower, location: reveal + SceneTheme.Placeholder.sketchFadeFraction),
                    .init(color: lower, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        } else {
            Rectangle()
        }
    }

    /// 单位坐标 → 小人外框坐标。
    private func point(_ unit: CGPoint) -> CGPoint {
        CGPoint(x: unit.x * size, y: unit.y * size)
    }

    private func glyph(_ name: String, side: CGFloat, color: Color) -> some View {
        Image(systemName: name)
            .resizable()
            .scaledToFit()
            .foregroundStyle(color)
            .frame(width: side, height: side)
    }
}
