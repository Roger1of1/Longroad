import Foundation

extension ActionConstants {

    /// 派生触发（规格 8.1 触发 2、3）的健康期校准：规格 8.1「派生触发的健康期触发率目标 ≤ 1 次 / 30 天，用用户自身前 60 天
    /// 数据回放校准」（阶段 4b 计划 Task 15 规则 B，裁定 R-A13）。只校准一次、只看首 60 天。
    public enum Calibration {

        /// 目标：≤ 1 次（上升沿）……
        public static let targetEpisodesPerPeriod: Int = 1

        /// ……每 30 个计数日（规格 8.1「≤ 1 次 / 30 天」）。率 = 上升沿 × 30 / 计数日 ≤ 1 按整数比较（上升沿 × 30 ≤ 计数日）。
        public static let targetPeriodDays: Int = 30

        /// 校准窗：首个打分日起 60 个下标 [first, first + 59]（规格 8.1「前 60 天」）；到期 = 首个打分日 + 60 之后的首次结算。
        public static let windowDays: Int = 60

        /// 某触发可评估的计数日 < 30 → 保持规格值（`insufficientData`）。
        // 裁定值，规格未给：至少要一个 30 天目标周期才估得出「每 30 天」的率（裁定 R-A13）。触发 3 的 60 日中位要 28 个样本，
        // 首 60 天里常态只有约 33 个可评估日；常态 < 30 则把窗延到首 90 天（校准清单第 22 条）。
        public static let minimumCountedDays: Int = targetPeriodDays

        /// θ₂ 的网格（岁，升序 = 由灵敏到严格）。首项 1.5 = 规格值；末项 3.5 = 表口径上界（≤ 4,000 步的 2.2 + 短睡的 1.3，
        /// 即只有「≤ 4,000 步且短睡」两天连着才成立）。取满足目标的最小值；全超取 3.5 并记 `cappedAtStrictest`。
        // 裁定值，规格未给网格：步长 0.5 岁（裁定 R-A13），进校准清单第 20 条。
        public static let behaviorAgeGrid: [Double] = [1.5, 2.0, 2.5, 3.0, 3.5]

        /// m₃ 的网格（微生命，升序）。首项 1.0 = 规格值。
        // 裁定值，规格未给网格：到 2 倍规格值为止（裁定 R-A13），进校准清单第 21 条。
        public static let microlifeMarginGrid: [Double] = [1.0, 1.25, 1.5, 2.0]
    }
}
