import CoreGraphics
import Foundation
import SceneEngine

/// 占位小人的画法（纯映射，测试直接断言）。**占位**：体型与精神头在真美术里作用在骨架与神态层上，
/// 这里只用符号的缩放、倾斜、不透明度粗略表达，保证各档在画面上可分辨，不代表成品的样子。
///
/// | 参数 | 占位表达 |
/// |---|---|
/// | 姿态 | 五个不同的 SF Symbol；读书另拿一本书 |
/// | κ 脊柱弯曲 | 整体前倾 κ × 40° × 0.5 |
/// | σ 步幅 | 走 / 跑时横向拉伸 × σ（规格：σ 只乘在走路与跑步骨架的步长上） |
/// | ρ 背包 | 背包符号边长 × (0.6 + 0.4ρ) |
/// | 拄杖 | 身前一根细杖 |
/// | ε 眼睛高光 | 头旁一颗星的不透明度 |
/// | 仰角 | 叠加在倾斜上：抬头后仰、低头前倾 |
/// | 抬脚 | 身高 0.88 + 0.12 × 抬脚；app 内走 / 跑的起伏幅度 |
/// | 不透明度 | 整个人物图层（线稿态忽略，改用线稿的固定淡度） |
struct PlaceholderFigureStyle: Sendable, Equatable {
    let symbolName: String
    /// 随身物的位置（随姿态）。
    let anchors: SceneTheme.Placeholder.FigureAnchors
    /// 手里的东西（读书时的书）。
    let heldSymbolName: String?
    let widthScale: CGFloat
    let heightScale: CGFloat
    /// 整体倾斜（度，正 = 向前 / 顺时针）。
    let leanDegrees: Double
    let sparkOpacity: Double
    /// 背包边长相对基准的倍数。
    let backpackScale: CGFloat
    let showsCane: Bool
    /// 小人线稿（`SketchFlags.figureSketch`）。
    let isSketch: Bool
    /// 整个人物图层的不透明度。
    let layerOpacity: Double
    /// 起伏（× 小人高，负 = 向上）与呼吸缩放；不动画时为 0 与 1。
    let bobOffset: CGFloat
    let breathScale: CGFloat

    /// `limbPhase`：渲染器自己按时刻取的肢体相位（`LimbClock`，阶段 6 裁定 R-P6-6：屏幕给的 `keyframePhase` 恒 0）；nil 时取参数里的
    ///（预览与测试直接给相位）。`animatesLimbs` 为假（组件、Reduce Motion）时相位不改画法。
    init(parameters: SceneParameters, animatesLimbs: Bool, limbPhase: Double? = nil) {
        typealias Metrics = SceneTheme.Placeholder
        let posture = parameters.posture
        let strides = posture == .walking || posture == .running
        let footLift = Self.unit(parameters.spirit.footLift)

        symbolName = Metrics.figureSymbol(posture)
        anchors = Metrics.anchors(posture)
        heldSymbolName = posture == .reading ? Metrics.bookSymbol : nil
        widthScale = strides ? CGFloat(max(parameters.body.strideScale, 0)) : 1
        heightScale = CGFloat(Metrics.heightFloor + (1 - Metrics.heightFloor) * footLift)
        leanDegrees = Self.unit(parameters.body.spineCurvature) * SceneConstants.Scene.Body.spineMaxDegrees
            * Metrics.leanPerSpineDegree
            - parameters.spirit.headPitchDegrees * Metrics.leanPerPitchDegree
        sparkOpacity = Self.unit(parameters.spirit.eyeBrightness)
        backpackScale = CGFloat(Metrics.backpackFloor + Metrics.backpackPerWeight * Self.unit(parameters.body.backpackWeight))
        showsCane = parameters.body.usesCane
        isSketch = parameters.sketch.contains(.figureSketch)
        layerOpacity = isSketch ? Metrics.sketchFigureOpacity : Self.unit(parameters.figureOpacity)

        let wave = sin(2 * .pi * (limbPhase ?? parameters.keyframePhase))
        if animatesLimbs && wave.isFinite {
            bobOffset = strides ? CGFloat(-abs(wave) * Metrics.bobAmplitude * footLift) : 0
            breathScale = strides ? 1 : CGFloat(1 + Metrics.breathAmplitude * wave)
        } else {
            bobOffset = 0
            breathScale = 1
        }
    }

    private static func unit(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }
}
