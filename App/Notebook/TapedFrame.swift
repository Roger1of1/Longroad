import SwiftUI

/// 胶带固定的画（D-UI-9「一条胶带固定画」；样稿 `.scene`、`.tape`）：画放进一个圆角 2 的框，一像素的细边与 1–2 pt 的软影
///（夜里只有细边，`lift-shadow` 夜里是透明的），顶边正中一条 112 × 28 的胶带，往上探出 12、逆时针转 2.5°。
///
/// - 框里放什么由调用方给：the onboarding tour's example picture (`TourPageView`). Home's picture no longer uses it: since D-UI-14
///   (variant P1) it is painted on the page, without tape or frame (`HomePicture`).
/// - 胶带是装饰：读屏不读、不接点击（画上的点击区与标识照旧挂在画上）。
struct TapedFrame<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .clipShape(RoundedRectangle(cornerRadius: 2))
            .overlay {
                RoundedRectangle(cornerRadius: 2)
                    .stroke(NotebookColor.sceneEdge.color, lineWidth: NotebookMetrics.hairline)
                    .padding(-0.5)
                    .accessibilityHidden(true)
            }
            .background {
                RoundedRectangle(cornerRadius: 2)
                    .fill(NotebookColor.paper.color)
                    .shadow(color: NotebookColor.liftShadow.color, radius: 1, x: 0, y: 1)
            }
            .overlay(alignment: .top) {
                TapeStrip()
                    .frame(width: 112, height: 28)
                    .rotationEffect(.degrees(-2.5))
                    .offset(y: -12)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}

/// 一条胶带（样稿 `.tape`）：半透明的胶带色，2 pt 亮、4 pt 暗的竖纹，两头撕过的毛边（14 个点的折线）。
/// 浅色下正片叠底（胶带下面的画透出来），夜里平铺（`--tape-blend: normal`）。
struct TapeStrip: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            NotebookColor.tape.color
            TapeGrain()
                .fill(NotebookColor.tapeGrain.color)
        }
        .clipShape(TornTapeEdge())
        .blendMode(colorScheme == .dark ? .normal : .multiply)
    }
}

/// 胶带的纹：每 6 pt 一道 2 pt 宽的竖条（样稿 `repeating-linear-gradient(90deg, … 0 2px, transparent 2px 6px)`）。
struct TapeGrain: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        var x: CGFloat = rect.minX
        while x < rect.maxX {
            path.addRect(CGRect(x: x, y: rect.minY, width: min(2, rect.maxX - x), height: rect.height))
            x += 6
        }
        return path
    }
}

/// 胶带撕过的两头（样稿 `clip-path: polygon(…)` 的 14 个点，按框的百分比）。放在文件级：`path(in:)` 是 nonisolated 的，
/// 不读主线程隔离的类型上的静态量。
private let tornTapePoints: [(x: CGFloat, y: CGFloat)] = [
    (0.02, 0), (0.98, 0), (1, 0.16), (0.976, 0.33), (1, 0.50), (0.972, 0.68), (0.996, 0.85),
    (0.98, 1), (0.02, 1), (0, 0.86), (0.026, 0.67), (0, 0.49), (0.023, 0.31), (0, 0.14),
]

/// 胶带撕过的两头。
struct TornTapeEdge: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        let corners: [CGPoint] = tornTapePoints.map { point in
            CGPoint(x: rect.minX + point.x * rect.width, y: rect.minY + point.y * rect.height)
        }
        path.addLines(corners)
        path.closeSubpath()
        return path
    }
}

#if DEBUG
/// 预览：一块占位的画（不是 SceneView），胶带固定在顶上；浅色与深色各一份。
private struct TapedFramePreview: View {
    var body: some View {
        TapedFrame {
            LinearGradient(
                colors: [NotebookColor.washCloud.color, NotebookColor.washClear.color],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 270)
        }
        .padding(.horizontal, NotebookMetrics.trailingGutter)
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, 48)
        .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
    }
}

#Preview("Taped frame, light") {
    TapedFramePreview()
}

#Preview("Taped frame, dark") {
    TapedFramePreview()
        .preferredColorScheme(.dark)
}
#endif
