import Foundation
import Ingestion

extension BackfillFill {

    /// 回填进度记录 → 首跑细线填到哪（A11，例外 E3）：阶段对上 `BackfillFill.Stage`（夜间历史 = WHOOP 那一步，只戴 Apple Watch 时是 Apple 夜
    /// 按 WHOOP 的形状回答；白天聚合 = HealthKit 那一步；全量重放）；完成或不需要为 nil（不画线）。
    /// 夜间历史四类资源各自的覆盖天数取记录自己的 `daysCovered`（调试页「x/90 天」同一个数，按各类自己的窗口右端）；白天聚合处理过的日子 =
    /// 落库的 + 算不出窗的 + 读失败的 + 有限历史界前跳过的（都算处理过，线不会停在半路）。窗长是 `BackfillPlanner.windowDays`。
    public static func fraction(_ progress: BackfillProgress) -> Double? {
        let stage: Stage
        switch progress.phase {
        case .whoop: stage = .nightHistory
        case .health: stage = .daytimeHistory
        case .replay: stage = .replay
        case .completed, .notNeeded: return nil
        }
        let window = BackfillPlanner.windowDays
        let nights = BackfillResource.allCases.map { resource in
            progress[resource].daysCovered(windowEnd: progress.window(for: resource).upperBound, windowDays: window)
        }
        let daytime = progress.dailiesIngested + progress.dailiesUnavailable + progress.dailiesFailed
            + (progress.dailiesBeforeAuthorizedHistory ?? 0)
        return fraction(stage: stage, nightDaysCovered: nights, daytimeDaysProcessed: daytime, windowDays: window)
    }
}
