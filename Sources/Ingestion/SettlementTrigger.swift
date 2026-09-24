import Foundation

/// 结算的触发来源。按优先级排列，但任意一个都能完成结算 —— 幂等保证重复无副作用。
///
/// 规格 11.4：放弃"每天早上一次"的时间语义，改为"当日首个 SCORED 出现即结算"。
public enum SettlementTrigger: String, Sendable, CaseIterable {
    /// WHOOP app 把睡眠写进 Apple Health 时唤醒。发生在其云端打分之后，是最强信号。
    case healthKitSleepObserver
    /// 用户打开 app 或点组件深链。
    case foreground
    /// 设备解锁后重跑 —— 锁定时 HealthKit 存储加密可能读不到。
    case protectedDataAvailable
    /// BGAppRefreshTask 兜底。系统不保证执行时间。
    case backgroundRefresh
    /// 首次启动回填（规格 11.3）完成、改变了历史之后的一次重结算：当天已结算且来源未变也重写，让今天的年龄与状态项用上回填后的历史
    ///（`SettlementCoordinator` 类型注释「回填之后的重结算」）。不并进在飞的普通结算——并进去就拿不到重写。
    case backfill
}
