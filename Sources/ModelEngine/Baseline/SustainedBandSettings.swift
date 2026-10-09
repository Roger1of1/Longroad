import Foundation

/// 坡度档滞回的两个旋钮（阶段 7 Task 16，裁定 R-P7-26）：7 日均值要越过带沿外 m 个半宽（回带内要进到带沿内 m 个半宽），
/// 且连续 n 个可评估日都如此，持续带位置才换。`(0, 1)` 与 2.12.0 的逐日带位置逐日相同（`noHysteresis`）。
///
/// 生产值只有一个（`production`，取自 `EngineParameters.SustainedBand`）；其余网格点只给回放实验室的离线变体（`TierPolicyVariant`）
/// 与测试用——引擎的公开入口不带这个参数（与 R-P7-D7 同一理由：不给 `replay` / `advance` 加变体参数）。
public struct SustainedBandSettings: Sendable, Hashable, Codable, Comparable, CustomStringConvertible {
    /// m：越沿的半宽倍数，[0, 1)。
    public let marginHalfWidths: Double
    /// n：连续可评估日数，≥ 1。
    public let requiredEvaluableDays: Int

    public init(marginHalfWidths: Double, requiredEvaluableDays: Int) {
        precondition(marginHalfWidths >= 0 && marginHalfWidths < 1, "m 必须在 [0, 1)：m ≥ 1 时带内的内沿会越过中心")
        precondition(requiredEvaluableDays >= 1, "n 必须 ≥ 1")
        self.marginHalfWidths = marginHalfWidths
        self.requiredEvaluableDays = requiredEvaluableDays
    }

    /// 生产值（`EngineParameters.SustainedBand`，预注册网格选定，裁定 R-P7-H7）。
    public static let production = SustainedBandSettings(
        marginHalfWidths: EngineParameters.SustainedBand.marginHalfWidths,
        requiredEvaluableDays: EngineParameters.SustainedBand.requiredEvaluableDays
    )

    /// (0, 1)：没有滞回，持续带 = 逐日带位置（2.12.0 的档位，计划 T16「(0, 1) = 现行」）。
    public static let noHysteresis = SustainedBandSettings(marginHalfWidths: 0, requiredEvaluableDays: 1)

    /// 预注册网格 m ∈ {0, 0.1, 0.2, 0.3} × n ∈ {1, 2, 3}（计划 T16、裁定 R-P7-26），按 (m, n) 升序。
    public static let grid: [SustainedBandSettings] = EngineParameters.SustainedBand.gridMargins.flatMap { m in
        EngineParameters.SustainedBand.gridDays.map { n in SustainedBandSettings(marginHalfWidths: m, requiredEvaluableDays: n) }
    }

    /// 离 (0, 1) 的网格步数：m 每 0.1 一步、n 每 1 天一步（平局规则，裁定 R-P7-H4）。
    public var gridSteps: Int {
        Int((marginHalfWidths / EngineParameters.SustainedBand.gridMarginStep).rounded()) + (requiredEvaluableDays - 1)
    }

    public static func < (lhs: SustainedBandSettings, rhs: SustainedBandSettings) -> Bool {
        (lhs.marginHalfWidths, lhs.requiredEvaluableDays) < (rhs.marginHalfWidths, rhs.requiredEvaluableDays)
    }

    /// 报告里的写法，如「(0.2, 2)」（Double 的最短十进制表示，与区域设置无关）。
    public var description: String {
        let m = marginHalfWidths == 0 ? "0" : "\(marginHalfWidths)"
        return "(\(m), \(requiredEvaluableDays))"
    }
}
