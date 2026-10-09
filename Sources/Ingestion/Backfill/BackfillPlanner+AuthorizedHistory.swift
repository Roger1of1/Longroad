import Foundation
import VitalsCore

extension BackfillPlanner {

    // MARK: - 有限历史（iOS 27，裁定 R-P7-I17）

    /// 只留窗起点不早于 `since` 的日聚合目标（`since` 为 nil 原样返回），另给跳过的个数；留下的顺序不变（断点续做靠它）。
    ///
    /// iOS 27 起本人可以只给 app「有限历史」：HealthKit 按样本的**结束**时刻过界，窗起点在界之前的白天读到的是半截或空的——那段历史是
    /// 「不知道」，不是「没有」。回填第 2 步与四项修订都先过这一道：不发注定读不全的查询，也不拿空读数盖掉库里已有的真数据
    ///（`HealthKitSource.appleDaily` 自己也会拒，这里是为了不白读，并把跳过的数清楚）。窗起点正好落在界上的留下：界之后结束的样本都读得到。
    public static func authorizedTargets(
        _ targets: [(cycleID: CycleID, window: Range<Date>)], since: Date?
    ) -> (targets: [(cycleID: CycleID, window: Range<Date>)], skipped: Int) {
        guard let since else { return (targets, 0) }
        let kept = targets.filter { $0.window.lowerBound >= since }
        return (kept, targets.count - kept.count)
    }

    /// 界往前放了没有：之前记过界（`previous` 非 nil），现在没有了（放开成完整历史）或更早了。放开之后，之前因界跳过的日聚合与 Apple 夜
    /// 读得到了，回填补读一次（`BackfillService` 类型注释「有限历史」）。头一次查到界、或界往后收，都不算。
    public static func authorizedHistoryWidened(from previous: Date?, to current: Date?) -> Bool {
        guard let previous else { return false }
        guard let current else { return true }
        return current < previous
    }
}
