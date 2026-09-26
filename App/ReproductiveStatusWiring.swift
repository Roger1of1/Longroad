import Foundation
import HealthKitSource
import ModelEngine

/// 生殖健康区间（避孕、妊娠、哺乳）的来源（阶段 7 Task 12，裁定 R-P7-M3；计划 R-P7-18、R-P7-G1）。
///
/// **现在：没有来源。** owner 还没批准读 HealthKit 的生殖三类（开放问题 Q2），引擎按 Q2「不同意」分支运行：`.unavailable` →
/// 宫内节育器规则对所有人（已登记周期 ≥ 3 个且周期长 CV < 20% 才建周期），孕期不特殊处理。
///
/// **批准后只改这一个文件**（引擎、`EngineService` 的续跑、组合根的周期模型都已按 `ReproductiveStatusCoverage` 接好）：把下面的实现换成
/// `.available(try await health.reproductiveStatus(from: .distantPast, to: now))`——读取失败照抛（`EngineService` 沿用上次的模型，与经期同一处理）。
/// `HealthKitSource.reproductiveStatus(from:to:)`、`HealthReadItem` 的三个读项与用途说明是 R-P7-G1 那次独立改动自己的内容（不落库、不进导出与诊断）。
enum ReproductiveStatusWiring {
    static func reproductiveStatus(health: HealthKitSource, now: Date) async throws -> ReproductiveStatusCoverage {
        .unavailable
    }
}
