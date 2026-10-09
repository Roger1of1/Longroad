import Foundation

/// 体型（规格 10.2 轴一）：脊柱弯曲 κ、步幅系数 σ、背包重量 ρ、拄杖。只表达基准年龄差值 Δ，不表达绝对年龄。
public struct BodyShape: Sendable, Equatable, Codable, Hashable {
    /// κ ∈ [0, 1]：脊柱上三个关节的累计前倾角占 `SceneConstants.Scene.Body.spineMaxDegrees`（40°）的比例。
    public let spineCurvature: Double
    /// σ：乘在步行与跑步骨架的步长上。
    public let strideScale: Double
    /// ρ：背包的大小与肩带下垂。
    public let backpackWeight: Double
    /// 偏老二级拄杖（带滞回，见 `BodyShapeSmoother`）。
    public let usesCane: Bool

    public init(spineCurvature: Double, strideScale: Double, backpackWeight: Double, usesCane: Bool) {
        self.spineCurvature = spineCurvature
        self.strideScale = strideScale
        self.backpackWeight = backpackWeight
        self.usesCane = usesCane
    }

    /// 持平档（Δ 节点 0）：κ 0.15 / σ 1.00 / ρ 0.7 / 不拄杖。校准中、用户关闭身体年龄或尚无周更时锁在这一档。
    public static let level = BodyShape(
        spineCurvature: SceneConstants.Scene.Body.spineCurvature[2],
        strideScale: SceneConstants.Scene.Body.strideScale[2],
        backpackWeight: SceneConstants.Scene.Body.backpackWeight[2],
        usesCane: false
    )
}
