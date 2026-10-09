import Foundation
import VitalsCore

/// 滚动的个人范围（阶段 7 Task 16，裁定 R-P7-27、R-P7-H5）：一段窗里有值的中位 ± max(倍数 × 样本 SD, 下限)。纯函数。
///
/// 调用方负责取窗与剔除（睡眠 RHR 的口径见 `EngineParameters.SleepRHRRange`：最近 28 行、不含当夜、合格夜）；窗里的 nil 是不合格或
/// 没有观测的夜，不参与。中心用中位（对单夜尖峰稳健，用户需求第一条「尖峰标出、不拖基线」），半宽用样本 SD（n − 1）。
/// C5 联合解读的实验室变体（J1 / J2）与 T20 的贡献因素「睡眠 RHR vs 你的范围」共用这一个函数。
public enum RollingPersonalRange {

    /// 有值的个数 < `minimumCount`（或 < 2，样本 SD 无定义）→ nil。`floor` 是半宽下限（≥ 0）。
    public static func range(
        values: [Double?], halfWidthSDMultiplier: Double, floor: Double, minimumCount: Int
    ) -> (center: Double, range: ClosedRange<Double>)? {
        let present = values.compactMap { $0 }
        guard present.count >= max(minimumCount, 2),
              let center = DeterministicStats.median(present),
              let sd = DeterministicStats.sampleSD(present) else { return nil }
        let halfWidth = max(halfWidthSDMultiplier * sd, floor)
        guard center.isFinite, halfWidth.isFinite else { return nil }
        return (center: center, range: (center - halfWidth)...(center + halfWidth))
    }
}
