import Foundation
import ModelEngine
import VitalsCore

/// 结算编排器看到的年龄引擎入口。生产实现是 `AgeService`；测试注入记录调用参数的假对象。
///
/// 编排器在写结算之前调它一次：给它目标周期、已配对的主睡眠、引擎当日输出（失败为 nil）、目标行（建不出为 nil）、
/// 上一周期的 Apple 白天聚合（昨日行为项；读不到为 nil）与结算时刻。周更节拍、状态的持久化、微生命换算都是实现内部的事。
public protocol AgeSettling: Sendable {
    /// - `output` / `row` 为 nil → 状态项 `.unavailable`，周更沿用上次估计（没有上次时才现算）。
    /// - `previousDaytime` 为 nil → 步数项按缺失（`DailyMicrolives.isPartial`）。
    func settle(
        cycle: CycleRecord,
        mainSleep: SleepRecord,
        output: DailyEngineOutput?,
        row: FeatureRow?,
        previousDaytime: AppleDailyRecord?,
        at: Date
    ) async throws -> AgeSettlement
}
