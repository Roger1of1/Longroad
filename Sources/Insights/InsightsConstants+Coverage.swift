import Foundation

extension InsightsConstants {
    /// 每夜覆盖（计划 Task 3）。
    public enum Coverage {
        /// 佩戴充分：上一白天窗有心率的 5 分钟桶 ≥ 120（= 10 小时；规格 4.4、阶段 2 R-16-1）。与 `Ingestion.DataQualityAssessor.minimumHeartBuckets`
        /// 同一个数：`Insights` 不能依赖 Ingestion（Ingestion 在结算时要调 `Insights`），所以这里写字面量，`AppCoreTests` 对拍两处相等（裁定 R-P7-56）。
        public static let minimumHeartBuckets = 120
        /// 一个心率桶的分钟数（R-16-1：5 分钟桶）。
        public static let minutesPerHeartBucket = 5.0
    }
}
