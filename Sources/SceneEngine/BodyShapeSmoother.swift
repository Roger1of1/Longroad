import Foundation

/// 体型的周更平滑与档间插值（规格 10.2 轴一「平滑」）：参数不按档跳变——先对后验均值 Δ 做半衰期 4 周的指数平滑，
/// 再在档中心节点之间线性插值取 κ / σ / ρ；拄杖是布尔量，按平滑后 Δ 加滞回。一次周更最多移动一小步，几个月里才看得出体型变了。
public enum BodyShapeSmoother {

    /// 周更推进：`smoothed = prev + α(Δ − prev)`，首次 = Δ；再推进拄杖滞回。
    ///
    /// 同一 `weekIndex` 重复调用无副作用（Task 11 的周更可能因追赶/重试被多次触发）；比上次更早的 `weekIndex` 同样忽略——
    /// 裁定：乱序的周更没有合法含义，忽略比二次平滑安全。非有限的 Δ 也忽略（状态不动）。
    public static func update(_ state: inout BodyShapeState, posteriorDelta: Double, weekIndex: Int) {
        guard posteriorDelta.isFinite else { return }
        if let last = state.lastWeekIndex, weekIndex <= last { return }
        let smoothed: Double
        if let previous = state.smoothedDelta {
            smoothed = previous + SceneConstants.Scene.Body.weeklyAlpha * (posteriorDelta - previous)
        } else {
            smoothed = posteriorDelta
        }
        state.smoothedDelta = smoothed
        state.lastWeekIndex = weekIndex
        state.caneOn = caneState(previous: state.caneOn, smoothedDelta: smoothed)
    }

    /// 读出体型：校准中或尚无周更 → 持平档；否则按平滑后 Δ 在节点间插值，拄杖取滞回状态。
    public static func shape(for state: BodyShapeState, isCalibrating: Bool) -> BodyShape {
        guard !isCalibrating, let delta = state.smoothedDelta else { return .level }
        return interpolatedShape(delta: delta, usesCane: state.caneOn)
    }

    // MARK: - 档间插值

    /// 相邻两档的交叉淡入：`lower` 是下档的下标，`weight ∈ [0, 1]` 是上档的权重，由 Δ 到两档节点的距离线性决定；
    /// Δ 在首节点以下 → (0, 0)，末节点以上 → (末 − 1, 1)。Δ 连续变化时权重连续不跳。
    static func blend(delta: Double) -> (lower: Int, weight: Double) {
        let centers = SceneConstants.Scene.Body.tierCenters
        let last = centers.count - 1
        guard delta > centers[0] else { return (0, 0) }
        guard delta < centers[last] else { return (last - 1, 1) }
        var index = 0
        while index + 1 < last, delta >= centers[index + 1] {
            index += 1
        }
        let weight = (delta - centers[index]) / (centers[index + 1] - centers[index])
        return (index, weight)
    }

    static func interpolatedShape(delta: Double, usesCane: Bool) -> BodyShape {
        let (lower, weight) = blend(delta: delta)
        typealias Body = SceneConstants.Scene.Body
        return BodyShape(
            spineCurvature: lerp(Body.spineCurvature, lower: lower, weight: weight),
            strideScale: lerp(Body.strideScale, lower: lower, weight: weight),
            backpackWeight: lerp(Body.backpackWeight, lower: lower, weight: weight),
            usesCane: usesCane
        )
    }

    private static func lerp(_ table: [Double], lower: Int, weight: Double) -> Double {
        table[lower] + (table[lower + 1] - table[lower]) * weight
    }

    // MARK: - 拄杖滞回

    /// 平滑后 Δ ≥ `caneOnDelta` 上杖；已拄杖时 Δ < `caneOffDelta` 才收杖。
    static func caneState(previous: Bool, smoothedDelta: Double) -> Bool {
        if previous {
            return smoothedDelta >= SceneConstants.Scene.Body.caneOffDelta
        }
        return smoothedDelta >= SceneConstants.Scene.Body.caneOnDelta
    }
}
