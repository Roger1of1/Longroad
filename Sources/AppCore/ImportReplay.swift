import Foundation
import Ingestion
import os
import Storage
import VitalsCore

/// 备份导入之后的整段重放——`VitalsStore.importEnvelope` 的调用约定（「调用方导入成功后必须 `forceReplay` 整段重放」；
/// 阶段 4 收口「备份覆盖面」补上：原先导入之后只走一次触发 2，当天已结算时引擎根本不跑）。
///
/// 为什么非做不可：
/// 1. 导入把观测并进了库，可能换掉了已处理过的行的内容而行的下标不变（备份里某夜的 recovery 更新）：增量前置条件 (iii) 引擎自己看不出来。
/// 2. 引擎种子写回了（`AppStateBackup`）：快照里记着旧种子，增量路径按快照里的种子推进（R-10-2）。种子、档案、换设备日期、假日表变了
///    引擎自己的前置条件 (iv)、(iv′)、(v)、(vi) 都抓得住（前提是组合根已按写回后的状态重建引擎服务；种子那一条是阶段 4 收口补的，
///    理由记 `seedChanged`，语义性重放）——这里的整段重放让它当场发生，而不是等下一次结算；导入前就在跑的旧引擎事后写回的旧种子快照，
///    同样由那一条在下一次运行时抓住。
///
/// 做法：
/// - 有引擎（组合根已按写回后的种子与设置重建）且库里有周期 → 以库里开始最晚的周期（多半就是今天结算的进行中周期）为目标
///   `run(forceReplay: true, earliestChange: nil)`：不试检查点，从第 0 行全量重放，快照、检查点整组换成新种子算的；
///   R-17-2 的事件集合照常（上次最后一行及之后 + 目标），今天的 `engineRun` 也按新状态重写。
/// - 没有引擎（档案缺失、HealthKit 还没就绪）、库里没有周期、或重放抛错 → 删掉快照行：之后第一次运行必走 `noSnapshot` 全量重放
///  （带导入去重，不重写已有 engineRun 的天），用的是那时 App Group 里的种子。不给增量路径留一份旧种子的快照。
public enum ImportReplay {
    /// 这次做了哪一种。
    public enum Outcome: Sendable, Equatable {
        /// 已全量重放到这个周期。
        case replayed(CycleID)
        /// 没能当场重放，快照行已删：下一次引擎运行全量重放。
        case snapshotDropped
    }

    private static let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "backup")

    /// 见类型注释。只有删快照行本身失败（SwiftData 写失败）才抛。
    public static func run(store: VitalsStore, engine: (any EngineRunning)?) async throws -> Outcome {
        if let engine {
            do {
                if let target = try await store.cycles(from: .distantPast, to: .distantFuture).last {
                    _ = try await engine.run(upTo: target.cycleID, forceReplay: true, earliestChange: nil)
                    logger.notice("备份导入后已全量重放到周期 \(target.cycleID.rawValue, privacy: .private(mask: .hash))")
                    return .replayed(target.cycleID)
                }
            } catch {
                logger.error("备份导入后的全量重放失败，改为删掉快照、下次运行全量重放：\(String(describing: error), privacy: .public)")
            }
        }
        try await store.deleteState(featureKey: EngineStateRecord.snapshotFeatureKey)
        logger.notice("备份导入后没有当场重放：快照已删，下一次引擎运行全量重放")
        return .snapshotDropped
    }
}
