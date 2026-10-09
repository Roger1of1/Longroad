import CoreGraphics
import SceneEngine

extension SceneTheme {

    /// 占位渲染器的全部几何与映射常量。**占位**：真美术（规格 10.8 分层合成器）替换 `PlaceholderRenderer` 时整段删除。
    /// 全部是裁定值，规格未给：只求六个参数在画面上可分辨、互不覆盖（规格 10.1「三者互不覆盖」），不求好看。
    enum Placeholder {

        // MARK: 小人：姿态 → SF Symbol（iOS 26 实有，测试逐个核对）

        static func figureSymbol(_ posture: Posture) -> String {
            switch posture {
            case .standing: "figure.stand"
            case .walking: "figure.walk"
            case .running: "figure.run"
            case .reading: "figure.seated.side.right"
            case .resting: "figure.cooldown"
            }
        }

        /// 随身物在小人外框里的位置（单位坐标，原点左上）：各姿态符号的朝向与重心不同，背包要在背后、书在手前、
        /// 高光在头旁、拄杖在身前。按 iOS 26 符号的实际轮廓目测定位（占位）。
        struct FigureAnchors: Sendable, Equatable {
            let backpack: CGPoint
            let held: CGPoint
            let spark: CGPoint
            let caneTop: CGPoint
            let caneBottom: CGPoint
        }

        static func anchors(_ posture: Posture) -> FigureAnchors {
            switch posture {
            case .standing:
                FigureAnchors(
                    backpack: CGPoint(x: 0.3, y: 0.36), held: CGPoint(x: 0.7, y: 0.5), spark: CGPoint(x: 0.76, y: 0.06),
                    caneTop: CGPoint(x: 0.72, y: 0.5), caneBottom: CGPoint(x: 0.82, y: 1)
                )
            case .walking:
                FigureAnchors(
                    backpack: CGPoint(x: 0.34, y: 0.38), held: CGPoint(x: 0.76, y: 0.46), spark: CGPoint(x: 0.8, y: 0.08),
                    caneTop: CGPoint(x: 0.74, y: 0.5), caneBottom: CGPoint(x: 0.9, y: 1)
                )
            case .running:
                FigureAnchors(
                    backpack: CGPoint(x: 0.32, y: 0.34), held: CGPoint(x: 0.8, y: 0.36), spark: CGPoint(x: 0.84, y: 0.06),
                    caneTop: CGPoint(x: 0.78, y: 0.46), caneBottom: CGPoint(x: 0.92, y: 1)
                )
            case .reading:
                FigureAnchors(
                    backpack: CGPoint(x: 0.14, y: 0.5), held: CGPoint(x: 0.56, y: 0.4), spark: CGPoint(x: 0.38, y: 0.06),
                    caneTop: CGPoint(x: 0.84, y: 0.42), caneBottom: CGPoint(x: 0.94, y: 1)
                )
            case .resting:
                FigureAnchors(
                    backpack: CGPoint(x: 0.66, y: 0.4), held: CGPoint(x: 0.3, y: 0.5), spark: CGPoint(x: 0.08, y: 0.3),
                    caneTop: CGPoint(x: 0.2, y: 0.5), caneBottom: CGPoint(x: 0.12, y: 1)
                )
            }
        }

        /// 读书时手里的书（规格 10.8「珊瑚红……在人手里（头巾、书）」；占位里珊瑚给了背包，书用赭色）。
        static let bookSymbol = "book.fill"
        /// 背包：大小表达 ρ。
        static let backpackSymbol = "backpack.fill"
        /// 眼睛高光的替身：不透明度 = ε。
        static let sparkSymbol = "sparkle"

        // MARK: 小人：体型（规格 10.2 轴一）

        /// 前倾角 = κ × 40° × 0.5：κ 的量纲是脊柱三关节累计前倾占 40°（`SceneConstants.Scene.Body.spineMaxDegrees`），
        /// 占位只有一个整体倾斜，取一半，偏老二级（κ 0.5）前倾 10°，不至于像要摔倒。
        static let leanPerSpineDegree: Double = 0.5
        /// 背包边长 = 小人高 × 0.34 × (0.6 + 0.4ρ)（阶段 3 计划 Task 13 常量表「ρ 作用：基准 × (0.6 + 0.4ρ)」）。
        static let backpackBaseFraction: CGFloat = 0.34
        static let backpackFloor: Double = 0.6
        static let backpackPerWeight: Double = 0.4
        /// 线稿与单色时背包改画墨线的不透明度（珊瑚只在彩色的完整小人身上出现）。
        static let backpackInkOpacity: Double = 0.45

        // MARK: 小人：精神头（规格 10.2 轴二）

        /// 仰角作用在整体倾斜上：+8° 抬头 → 后仰 4°，−8° 低头 → 前倾 4°。
        static let leanPerPitchDegree: Double = 0.5
        /// 身高 = 0.88 + 0.12 × 抬脚：拖着腿（0.4）的小人矮一截，抖擞（1.0）的全高。
        static let heightFloor: Double = 0.88
        /// 高光替身边长（× 小人高）。
        static let sparkFraction: CGFloat = 0.26

        // MARK: 小人：动画（仅 app 满屏；相位由占位小人层自己的 TimelineView 按 `LimbClock` 取）

        /// 走 / 跑一步的起伏：|sin 2πφ| × 0.05 × 抬脚（× 小人高）。
        static let bobAmplitude: Double = 0.05
        /// 站、坐、歇的呼吸：缩放 1 + 0.02 × sin 2πφ。
        static let breathAmplitude: Double = 0.02

        // MARK: 线稿态（规格 10.6）

        /// 小人线稿的整体不透明度（线稿态忽略 `figureOpacity`）。
        static let sketchFigureOpacity: Double = 0.55
        /// 「描完一半」：自上而下描完一半，下一段渐淡到 `sketchLowerOpacity`。
        static let sketchRevealFraction: Double = 0.5
        static let sketchFadeFraction: Double = 0.14
        /// 线稿下半身留下的淡稿（× 线稿淡度）：只淡、不淡到没有——脚要踩在坡线上。原先淡到全透明，最低可见处停在半身，
        /// 小人看起来悬在坡线上方（阶段 3 收尾修正）。0.45 × 0.55 ≈ 0.25 的不透明度，比描完的上半身明显淡，仍看得见落脚。
        static let sketchLowerOpacity: Double = 0.45
        /// 虚线坡面的不透明度。
        static let dashedGroundOpacity: Double = 0.6

        // MARK: 天空与坡（规格 10.1「天空」、10.8「天空是一整片从杏色到淡紫的光」）

        /// 多云时地平线的杏色掺雾比例。
        static let cloudyHorizonMist: Double = 0.5
        /// 雨天天顶的灰蓝掺雾比例。
        static let rainZenithMist: Double = 0.55
        /// 雨天坡面「略沉」：沙色往更暗的冷色（浅色灰蓝、深色纸）掺的比例（规格 10.1「雨 = 云 + 雨丝，坡面颜色略沉」）。
        static let rainGroundShade: Double = 0.2

        // MARK: 投影虚线与计时细线

        static let projectionDash: [CGFloat] = [3, 4]
        /// 投影虚线抬离坡线的距离（pt），免得压在 2.5 pt 的坡线上。
        static let projectionLift: CGFloat = 4
        static let projectionLineWidth: CGFloat = 1.5
        static let projectionOpacity: Double = 0.85
        /// 投影终点小圆半径。
        static let projectionEndRadius: CGFloat = 2.5
        /// 计时细线最短长度（× 小人高）：一段 5 分钟走动的 Δu 只有几 pt，短于此看不出在动。
        static let trackMinLengthFraction: CGFloat = 0.9
        /// 计时细线在坡线下方的距离（× 小人高），与坡线上方的投影虚线分开。
        static let trackOffsetFraction: CGFloat = 0.16

        // MARK: 各尺寸族的构图（x 按宽、y 按高、尺寸按短边的比例）

        struct CanvasMetrics: Sendable, Equatable {
            /// 坡起点（u = 0）的 x。
            let slopeStartX: Double
            /// 坡终点（u = 1）的 x 上限：坡太陡放不下时缩短坡长，**不改角度**。
            let slopeEndX: Double
            /// 坡脚（起点）的 y。
            let baselineY: Double
            /// 坡顶上方留给小人与边距的最小空白 y。
            let topMarginY: Double
            /// 小人高（× 短边）。
            let figureSize: Double
            /// 天气符号中心与边长。
            let weatherCenterX: Double
            let weatherCenterY: Double
            let weatherSize: Double
            /// 圆形族没有坡，小人放在固定中心（x, y 比例）。
            let figureCenterX: Double
            let figureCenterY: Double
        }

        static func metrics(for canvas: SceneCanvas) -> CanvasMetrics {
            switch canvas {
            case .systemSmall:
                CanvasMetrics(
                    slopeStartX: 0.12, slopeEndX: 0.80, baselineY: 0.84, topMarginY: 0.08, figureSize: 0.30,
                    weatherCenterX: 0.84, weatherCenterY: 0.17, weatherSize: 0.20, figureCenterX: 0.5, figureCenterY: 0.5
                )
            case .systemMedium:
                CanvasMetrics(
                    slopeStartX: 0.08, slopeEndX: 0.80, baselineY: 0.84, topMarginY: 0.06, figureSize: 0.30,
                    weatherCenterX: 0.91, weatherCenterY: 0.2, weatherSize: 0.22, figureCenterX: 0.5, figureCenterY: 0.5
                )
            case .accessoryRectangular:
                CanvasMetrics(
                    slopeStartX: 0.07, slopeEndX: 0.74, baselineY: 0.9, topMarginY: 0.04, figureSize: 0.5,
                    weatherCenterX: 0.88, weatherCenterY: 0.3, weatherSize: 0.38, figureCenterX: 0.5, figureCenterY: 0.5
                )
            case .accessoryCircular:
                CanvasMetrics(
                    slopeStartX: 0.5, slopeEndX: 0.5, baselineY: 0.5, topMarginY: 0, figureSize: 0.52,
                    weatherCenterX: 0.74, weatherCenterY: 0.24, weatherSize: 0.26, figureCenterX: 0.42, figureCenterY: 0.6
                )
            case .appScreen:
                CanvasMetrics(
                    slopeStartX: 0.1, slopeEndX: 0.84, baselineY: 0.7, topMarginY: 0.12, figureSize: 0.26,
                    weatherCenterX: 0.82, weatherCenterY: 0.12, weatherSize: 0.2, figureCenterX: 0.5, figureCenterY: 0.5
                )
            }
        }
    }
}
