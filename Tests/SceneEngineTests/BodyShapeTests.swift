import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// 规格 10.2 轴一：体型五档、半衰期 4 周的指数平滑、档间交叉淡入、拄杖滞回、校准中锁持平。
@Suite("BodyShapeSmoother")
struct BodyShapeTests {

    private typealias Body = SceneConstants.Scene.Body

    @Test("常量表逐条与规格 10.2 / 简报一致：节点、κ/σ/ρ、拄杖滞回、40°、半衰期 4 周 α = 0.15910")
    func constantsMatchBrief() {
        #expect(Body.tierCenters == [-5, -2.5, 0, 2.5, 5])
        #expect(Body.spineCurvature == [0, 0.05, 0.15, 0.35, 0.50])
        #expect(Body.strideScale == [1.15, 1.05, 1.00, 0.85, 0.70])
        #expect(Body.backpackWeight == [0.3, 0.5, 0.7, 0.9, 1.0])
        #expect(Body.caneOnDelta == 5)
        #expect(Body.caneOffDelta == 4.5)
        #expect(Body.spineMaxDegrees == 40)
        #expect(Body.halfLifeWeeks == 4)
        #expect(isApproximatelyEqual(Body.weeklyAlpha, 0.15910, tolerance: 0.00001))
        #expect(BodyShape.level == BodyShape(spineCurvature: 0.15, strideScale: 1.00, backpackWeight: 0.7, usesCane: false))
    }

    @Test("体型平滑：固定 Δ 序列的黄金值——12 周 Δ 从 0 跳到 −4：第 1 周 −0.636、第 4 周 −2.0（半衰期）、第 12 周 −3.5")
    func goldenSmoothing() {
        var state = BodyShapeState()
        BodyShapeSmoother.update(&state, posteriorDelta: 0, weekIndex: 0)
        #expect(state.smoothedDelta == 0)   // 首次 = Δ
        var byWeek: [Int: Double] = [:]
        for week in 1...12 {
            BodyShapeSmoother.update(&state, posteriorDelta: -4, weekIndex: week)
            byWeek[week] = state.smoothedDelta
        }
        #expect(isApproximatelyEqual(byWeek[1] ?? .nan, -0.636, tolerance: 0.002))
        #expect(isApproximatelyEqual(byWeek[4] ?? .nan, -2.0, tolerance: 1e-9))     // 半衰期：4 周走完一半
        #expect(isApproximatelyEqual(byWeek[12] ?? .nan, -3.5, tolerance: 1e-9))    // 三个半衰期：7/8
        #expect(state.lastWeekIndex == 12)
        #expect(!state.caneOn)
    }

    @Test("体型同一周重复更新无副作用；更早的周序号同样忽略；非有限 Δ 忽略")
    func idempotentWithinWeek() {
        var state = BodyShapeState()
        BodyShapeSmoother.update(&state, posteriorDelta: 0, weekIndex: 10)
        BodyShapeSmoother.update(&state, posteriorDelta: -4, weekIndex: 11)
        let once = state
        BodyShapeSmoother.update(&state, posteriorDelta: -4, weekIndex: 11)
        #expect(state == once)
        BodyShapeSmoother.update(&state, posteriorDelta: -4, weekIndex: 11)
        #expect(state == once)
        // 乱序：更早的周不推进。
        BodyShapeSmoother.update(&state, posteriorDelta: 8, weekIndex: 9)
        #expect(state == once)
        // 非有限 Δ 不推进（状态不变，周序号也不动）。
        BodyShapeSmoother.update(&state, posteriorDelta: .nan, weekIndex: 12)
        #expect(state == once)
        // 下一周正常推进。
        BodyShapeSmoother.update(&state, posteriorDelta: -4, weekIndex: 12)
        #expect(state != once)
        #expect(state.lastWeekIndex == 12)
    }

    @Test("体型节点插值与端点钳制：Δ −7 取年轻二级、+7 取偏老二级并拄杖；−1.25 在年轻一级与持平之间各半")
    func interpolationAndClamping() {
        var young = BodyShapeState()
        BodyShapeSmoother.update(&young, posteriorDelta: -7, weekIndex: 1)
        let youngShape = BodyShapeSmoother.shape(for: young, isCalibrating: false)
        #expect(youngShape == BodyShape(spineCurvature: 0, strideScale: 1.15, backpackWeight: 0.3, usesCane: false))

        var old = BodyShapeState()
        BodyShapeSmoother.update(&old, posteriorDelta: 7, weekIndex: 1)
        let oldShape = BodyShapeSmoother.shape(for: old, isCalibrating: false)
        #expect(oldShape == BodyShape(spineCurvature: 0.5, strideScale: 0.7, backpackWeight: 1.0, usesCane: true))

        var half = BodyShapeState()
        BodyShapeSmoother.update(&half, posteriorDelta: -1.25, weekIndex: 1)
        let halfShape = BodyShapeSmoother.shape(for: half, isCalibrating: false)
        #expect(isApproximatelyEqual(halfShape.spineCurvature, 0.10, tolerance: 1e-12))
        #expect(isApproximatelyEqual(halfShape.strideScale, 1.025, tolerance: 1e-12))
        #expect(isApproximatelyEqual(halfShape.backpackWeight, 0.60, tolerance: 1e-12))
        #expect(!halfShape.usesCane)

        // 节点上恰取表值。
        for (index, center) in Body.tierCenters.enumerated() {
            let shape = BodyShapeSmoother.interpolatedShape(delta: center, usesCane: false)
            #expect(isApproximatelyEqual(shape.spineCurvature, Body.spineCurvature[index], tolerance: 1e-12), "节点 \(center)")
            #expect(isApproximatelyEqual(shape.strideScale, Body.strideScale[index], tolerance: 1e-12), "节点 \(center)")
            #expect(isApproximatelyEqual(shape.backpackWeight, Body.backpackWeight[index], tolerance: 1e-12), "节点 \(center)")
        }
    }

    @Test("相邻两档交叉淡入的权重由 Δ 到节点的距离定：Δ 以 0.01 步慢变时 κ/σ/ρ 连续、不跳")
    func blendIsContinuous() {
        // 表中相邻档最大坡度 0.2 / 2.5 = 0.08 每岁 → 每步 0.01 岁最多变 0.0008。
        let maxStep = 0.08 * 0.01 + 1e-12
        var previous = BodyShapeSmoother.interpolatedShape(delta: -6, usesCane: false)
        for step in 1...1_200 {
            let delta = -6 + Double(step) * 0.01   // 不累加，避免浮点漂移
            let shape = BodyShapeSmoother.interpolatedShape(delta: delta, usesCane: false)
            #expect(abs(shape.spineCurvature - previous.spineCurvature) <= maxStep, "κ 在 Δ = \(delta) 跳变")
            #expect(abs(shape.strideScale - previous.strideScale) <= maxStep, "σ 在 Δ = \(delta) 跳变")
            #expect(abs(shape.backpackWeight - previous.backpackWeight) <= maxStep, "ρ 在 Δ = \(delta) 跳变")
            previous = shape
        }

        // 权重本身：段内线性，到达节点时下段权重 0 与上段权重 1 给出同一体型。
        let (lower, weight) = BodyShapeSmoother.blend(delta: -1.25)
        #expect(lower == 1)
        #expect(isApproximatelyEqual(weight, 0.5, tolerance: 1e-12))
        #expect(BodyShapeSmoother.blend(delta: -9).lower == 0 && BodyShapeSmoother.blend(delta: -9).weight == 0)
        #expect(BodyShapeSmoother.blend(delta: 9).lower == 3 && BodyShapeSmoother.blend(delta: 9).weight == 1)
    }

    @Test("拄杖滞回 5.0 上 / 4.5 下（SceneEngine 3.4.0，与「±4 持平」对齐）：Δ 5.0 出现、4.6 仍在、4.4 收起；4.5–5 之间保持原状")
    func caneHysteresis() {
        // 纯判定
        #expect(BodyShapeSmoother.caneState(previous: false, smoothedDelta: 4.0) == false, "持平带里的人不拄杖（3.3.0 这里会拄）")
        #expect(BodyShapeSmoother.caneState(previous: false, smoothedDelta: 4.9) == false)
        #expect(BodyShapeSmoother.caneState(previous: false, smoothedDelta: 5.0) == true)
        #expect(BodyShapeSmoother.caneState(previous: true, smoothedDelta: 4.6) == true)
        #expect(BodyShapeSmoother.caneState(previous: true, smoothedDelta: 4.5) == true)
        #expect(BodyShapeSmoother.caneState(previous: true, smoothedDelta: 4.4) == false)

        // 经周更推进：5.0（上杖）→ 4.841（保持）→ 4.071（收杖）→ 5.014（再上杖）。
        var state = BodyShapeState()
        BodyShapeSmoother.update(&state, posteriorDelta: 5.0, weekIndex: 1)
        #expect(state.caneOn)
        BodyShapeSmoother.update(&state, posteriorDelta: 4.0, weekIndex: 2)
        #expect(isApproximatelyEqual(state.smoothedDelta ?? .nan, 4.841, tolerance: 0.001))
        #expect(state.caneOn)
        BodyShapeSmoother.update(&state, posteriorDelta: 0, weekIndex: 3)
        #expect(isApproximatelyEqual(state.smoothedDelta ?? .nan, 4.071, tolerance: 0.001))
        #expect(!state.caneOn)
        BodyShapeSmoother.update(&state, posteriorDelta: 10, weekIndex: 4)
        #expect(isApproximatelyEqual(state.smoothedDelta ?? .nan, 5.014, tolerance: 0.001))
        #expect(state.caneOn)
        #expect(BodyShapeSmoother.shape(for: state, isCalibrating: false).usesCane)
    }

    @Test("体型平滑：4 周半衰期的均龄 ≈ 5.3 周（钉住「约 3 个月窗」的等价：同均龄的等权窗 ≈ 11.6 周）")
    func smoothingMeanAgeMatchesThreeMonthWindow() {
        let alpha = Body.weeklyAlpha
        // 逐项求和 Σ k·α(1 − α)^k（截到 400 周，尾项 < 1e-25）。
        var meanAge = 0.0
        var weight = alpha
        for k in 0..<400 {
            meanAge += Double(k) * weight
            weight *= 1 - alpha
        }
        #expect(isApproximatelyEqual(meanAge, Body.meanAgeWeeks, tolerance: 1e-9))
        #expect(isApproximatelyEqual(Body.meanAgeWeeks, 5.285, tolerance: 0.001))
        let equivalentWindow = 2 * Body.meanAgeWeeks + 1
        #expect((11...12).contains(equivalentWindow), "等权窗 \(equivalentWindow) 周 ≈ 3 个月")
    }

    @Test("校准中体型锁持平；尚无周更也持平")
    func calibratingLocksLevel() {
        var state = BodyShapeState()
        BodyShapeSmoother.update(&state, posteriorDelta: 6, weekIndex: 1)
        #expect(BodyShapeSmoother.shape(for: state, isCalibrating: true) == .level)
        #expect(BodyShapeSmoother.shape(for: state, isCalibrating: false) != .level)
        #expect(BodyShapeSmoother.shape(for: BodyShapeState(), isCalibrating: false) == .level)
    }

    @Test("BodyShapeState / BodyShape Codable 往返后相等")
    func codable() throws {
        var state = BodyShapeState()
        BodyShapeSmoother.update(&state, posteriorDelta: 4.2, weekIndex: 7)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(state)
        #expect(try JSONDecoder().decode(BodyShapeState.self, from: data) == state)
        let empty = try encoder.encode(BodyShapeState())
        #expect(try JSONDecoder().decode(BodyShapeState.self, from: empty) == BodyShapeState())
        let shape = BodyShapeSmoother.shape(for: state, isCalibrating: false)
        #expect(try JSONDecoder().decode(BodyShape.self, from: encoder.encode(shape)) == shape)
    }
}
