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
}
