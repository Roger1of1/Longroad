import Foundation
import Testing
@testable import AgeEngine

/// 规格 6.2 一致性检查（引擎测试，不是运行时路径）：β_joint = R⁻¹ β_marg，r_joint = β_joint / β_marg 钳制 [0.3, 1.0]。
@Suite("RetentionConsistencyCheck")
struct RetentionConsistencyCheckTests {

    @Test("高斯消元：单位阵原样返回；3×3 已知解；需要换主元的矩阵")
    func solverKnownSystems() {
        let identity: [[Double]] = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
        #expect(RetentionConsistencyCheck.solve(identity, [1, -2, 3]) == [1, -2, 3])
        // 2x + y − z = 8；−3x − y + 2z = −11；−2x + y + 2z = −3 → x 2, y 3, z −1
        let a: [[Double]] = [[2, 1, -1], [-3, -1, 2], [-2, 1, 2]]
        let x = RetentionConsistencyCheck.solve(a, [8, -11, -3])
        #expect(isApproximatelyEqual(x[0], 2, tolerance: 1e-12))
        #expect(isApproximatelyEqual(x[1], 3, tolerance: 1e-12))
        #expect(isApproximatelyEqual(x[2], -1, tolerance: 1e-12))
        // 第一列首元为 0，必须换主元
        let pivoting: [[Double]] = [[0, 1], [1, 0]]
        #expect(RetentionConsistencyCheck.solve(pivoting, [5, 7]) == [7, 5])
    }

    @Test("R⁻¹ 一致性检查回归夹具：sleepRHR 符号翻转被钳到 0.3；VO2 max 被步速/步数吸收到 0.55（偏差 −0.35，记录）；其余偏差 ≤ 0.2（SRI 3.4.0 曲线的端到端斜率）")
    func jointRetentionFixture() {
        // β_marg（有利方向）= [−0.278524, −0.090663, −0.2625, −0.255667, −0.173283]
        //（SRI 3.4.0 起取五分位曲线 Q1→Q5 中位的端到端斜率 ln(0.70)/24.7 × SD 12；3.3.0 的线性给 −0.167114）
        // β_joint = R⁻¹ β_marg = [−0.152191, +0.018343, −0.154529, −0.129451, −0.130247]
        // r_joint = β_joint / β_marg = [0.5464, −0.2023, 0.5887, 0.5063, 0.7516] → 钳制 [0.3, 1.0] → [0.5464, 0.3, 0.5887, 0.5063, 0.7516]
        // 与经验 [0.90, 0.75, 0.50, 0.55, 0.85] 的偏差 = [−0.3536, −0.45, +0.0887, −0.0437, −0.0984]
        // 规格 6.2 明说 RHR 会翻转；VO2 max 的偏差是 R⁻¹ 对称去重的固有结果（它与步速 0.50、步数 0.35 相关最强），
        // 经验证据里是 VO2 max 吸收别人而不是被吸收，故两者都「以经验 r 为准并记录」。
        typealias C = AgeParameters.Correlation
        let joint = RetentionConsistencyCheck.jointRetention(correlation: C.matrix, marginalLnHRPerSD: C.marginalLnHRPerSD)
        #expect(joint.count == 5)
        #expect(isApproximatelyEqual(joint[C.Axis.vo2Max.rawValue], 0.5464, tolerance: 1e-3))
        #expect(joint[C.Axis.sleepRHR.rawValue] == C.jointRetentionClamp.lowerBound)
        #expect(isApproximatelyEqual(joint[C.Axis.steps.rawValue], 0.5887, tolerance: 1e-3))
        #expect(isApproximatelyEqual(joint[C.Axis.walkingSpeed.rawValue], 0.5063, tolerance: 1e-3))
        #expect(isApproximatelyEqual(joint[C.Axis.sleepRegularity.rawValue], 0.7516, tolerance: 1e-3))
        #expect(joint.allSatisfy { C.jointRetentionClamp.contains($0) })

        // 未钳制的 RHR 比值确实为负（符号翻转），不是恰好落在 0.3
        let rawJoint = RetentionConsistencyCheck.solve(C.matrix, C.marginalLnHRPerSD)
        #expect(rawJoint[C.Axis.sleepRHR.rawValue] / C.marginalLnHRPerSD[C.Axis.sleepRHR.rawValue] < 0)

        let flagged = RetentionConsistencyCheck.flaggedAxes(joint: joint, empirical: C.empiricalRetention)
        #expect(flagged == [C.Axis.vo2Max.rawValue, C.Axis.sleepRHR.rawValue])
        for axis in C.Axis.allCases where !flagged.contains(axis.rawValue) {
            #expect(abs(joint[axis.rawValue] - C.empiricalRetention[axis.rawValue]) <= C.tolerance, "\(axis)")
        }
    }

    @Test("对角相关矩阵下联合保留比恒为 1；比值超过 1 被钳到 1.0")
    func identityCorrelationKeepsMarginals() {
        let identity: [[Double]] = (0..<5).map { i in (0..<5).map { $0 == i ? 1.0 : 0.0 } }
        let joint = RetentionConsistencyCheck.jointRetention(correlation: identity, marginalLnHRPerSD: AgeParameters.Correlation.marginalLnHRPerSD)
        #expect(joint == [1, 1, 1, 1, 1])
        // 负相关 + 同号 β → 联合系数放大 → 比值 > 1 → 钳到 1.0
        let amplifying: [[Double]] = [[1, -0.5], [-0.5, 1]]
        #expect(RetentionConsistencyCheck.jointRetention(correlation: amplifying, marginalLnHRPerSD: [-1, -1]) == [1, 1])
    }

    @Test("flaggedAxes 只报偏差严格大于容差的轴")
    func flaggedAxesUsesStrictTolerance() {
        #expect(RetentionConsistencyCheck.flaggedAxes(joint: [0.7, 0.5, 0.3], empirical: [0.85, 0.75, 0.6], tolerance: 0.2) == [1, 2])
        #expect(RetentionConsistencyCheck.flaggedAxes(joint: [0.7, 0.55], empirical: [0.85, 0.5], tolerance: 0.2).isEmpty)
    }
}
