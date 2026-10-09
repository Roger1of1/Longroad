import Foundation

extension InsightsConstants {
    /// 置信三档（裁定 R-P7-5；校准清单第 48 条）。
    public enum Confidence {
        /// 7 日窗有效 HRV 夜少于这个数没有档（haze 全；规格 5.5 的 ≥ 3 夜门）。
        public static let minimumWeekNights = 3
        /// 7 日窗有效 HRV 夜达到这个数才可能 high（Plews 2014「理想 5 天」）。
        public static let highWeekNights = 5
        /// 会压低**准备度**置信的「部分」haze 原因（裁定 R-P7-E4）：目前没有。三个部分原因（昨天手表佩戴不足、HealthKit 读不到、身体年龄
        /// 校准中）只关小人与体型（`Haze.partial` 的「小人线稿 / 体型锁，坡度照常」），准备度只读 WHOOP 的 HRV 与带——把它们当作「今天的
        /// 判断数据偏少」会让坡度在身体年龄校准的头几周一律收向 Steady（回放：新用户第 5 周起每天都是）。以后真有关系到 HRV 读数的部分原因
        /// 就加进这里。
        public static let readinessPartialReasons: Set<HazeReason> = []
    }
}
