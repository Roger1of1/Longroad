import Foundation
import ModelEngine
import VitalsCore

/// 结算编排器看到的引擎入口。生产实现是 `EngineService`；测试注入记录调用的假对象。
///
/// 只有一个要求，因为编排器只需要两件事：让引擎推进到目标周期，拿回当日输出（标签进结算记录）。
/// 快照、事件、重放策略都是 `EngineService` 内部的事。
public protocol EngineRunning: Sendable {
    /// 见 `EngineService.run(upTo:forceReplay:)`。目标周期不在库里时返回 nil。
    func run(upTo cycleID: CycleID, forceReplay: Bool) async throws -> DailyEngineOutput?

    /// 审查第三步 S1：同上，另带「这次触发里最早变化的时刻」——`forceReplay` 或目标已处理时，引擎据此从变化之前的检查点续跑
    /// 而不是从第 0 行全量重放（`EngineService` 类型注释「从检查点续跑」）。nil = 不知道变在哪（导入、没有变化），照旧全量。
    /// 必须**不晚于**任何一处变化：拿不准就给更早的时刻。默认实现丢掉它、转发给两参数版本（只实现旧方法的假引擎不用改）。
    func run(upTo cycleID: CycleID, forceReplay: Bool, earliestChange: Date?) async throws -> DailyEngineOutput?

    /// 阶段 7 Task 19：引擎此刻的事后改标（`EngineService.currentRelabels()`，键是绝对行下标）。当天的报告数 7 日窗的有效夜要并上它
    /// （与 SWC 带同一口径）。默认实现返回空（只实现 `run` 的假引擎不用改）。
    func currentRelabels() async -> [Int: ContextLabel]
}

extension EngineRunning {
    public func run(upTo cycleID: CycleID, forceReplay: Bool, earliestChange: Date?) async throws -> DailyEngineOutput? {
        try await run(upTo: cycleID, forceReplay: forceReplay)
    }

    public func currentRelabels() async -> [Int: ContextLabel] { [:] }
}
