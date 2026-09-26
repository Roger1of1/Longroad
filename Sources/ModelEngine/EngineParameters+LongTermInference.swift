import Foundation

extension EngineParameters {
    /// 长期层推断（阶段 7 Task 17，审计第 8 项、缺陷 13；执行口径见计划 T17、裁定 R-P7-H9）。生产取 `LongTermInferenceSettings.production`
    ///（现行 `dlmPosterior`、没有同比）；这里的常量只给 HAC / AR(1) GLS 与同比用。
    public enum LongTermInference {
        /// Newey–West 的最大滞后（日历日）：L = min(7, ⌊n / 4⌋)（计划 T17「规则」）。
        public static let hacMaximumLag = 7
        /// 同上的除数：⌊n / 4⌋。
        public static let hacLagDivisor = 4
        /// 回归至少要几个点（两个参数、自由度 ≥ 1）。样本门另按 `LongTermChangeTest.effectiveWeeklySampleCount`（与现行同一个门）。
        public static let minimumPoints = 3
        /// AR(1) GLS 的 φ̂ 裁到 ±0.99（只为数值稳定：相邻对的相关系数不收缩，计划 T17「不收缩」）。
        public static let ar1PhiBound = 0.99
        /// 同比：近 56 天对去年同期（往回 365 天）。
        public static let yearOverYearLagDays = 365
        /// 同比从首个打分日 + 365 + 56 天起才评估（去年同期的 56 天整段在首个打分日之后）。
        public static let yearOverYearStartDays = 365 + 56
        /// 同比两段各自至少这么多个入滤波的夜（与 8 周斜率的样本门同，56 天里 32 夜）。
        public static let yearOverYearMinimumPoints = 32
    }
}
