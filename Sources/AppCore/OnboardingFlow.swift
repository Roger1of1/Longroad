import Foundation

/// 首次启动的走法（规格 10.7；阶段 6 第 3.2 节、裁定 R-P6-20）。纯函数：给当前一步与已知事实，出下一步。
///
/// - 顺序固定：价值说明 → 夜间数据（WHOOP 或 Apple Watch）→ HealthKit → 档案 → WHOOP 步数写入提示 → 通知 → 试用 → 最后一屏。
/// - 价值说明在最前；试用在连接之后、收尾之前（R-P6-20：连不上 WHOOP 的人不该先烧掉试用期）。
/// - 「WHOOP 步数写入」一步只在 HealthKit 里检测到 WHOOP 来源的步数时出现（规格 10.7「检测到 `com.whoop.iphone` 来源的
///   `stepCount` 时在此提示」）；没检测到（或还读不到）就跳过，设置页另有同一提示。
/// - 试用一步只在权益还没放行时出现（`showsTrial`；调用方把「未判定」当未放行——宁可多一步，不跳过试用）。
/// - 夜间数据一步没有「以后再说」（两条路必选一条，R-P6-34）；健康、通知、试用可以先跳过，之后在设置页补做。
public enum OnboardingFlow {

    public static let first: OnboardingStep = .tour

    /// 下一步；最后一屏之后为 nil（引导结束）。
    public static func next(after step: OnboardingStep, hasWhoopStepWrites: Bool, showsTrial: Bool) -> OnboardingStep? {
        switch step {
        case .tour: .whoop
        case .whoop: .health
        case .health: .profile
        case .profile: hasWhoopStepWrites ? .whoopWrites : .notifications
        case .whoopWrites: .notifications
        case .notifications: showsTrial ? .trial : .finale
        case .trial: .finale
        case .finale: nil
        }
    }

    /// 实际会走的步骤序列（引导顶部的进度点与「上一步」用）。
    public static func steps(hasWhoopStepWrites: Bool, showsTrial: Bool) -> [OnboardingStep] {
        var steps: [OnboardingStep] = [first]
        while let last = steps.last, let next = next(after: last, hasWhoopStepWrites: hasWhoopStepWrites, showsTrial: showsTrial) {
            steps.append(next)
        }
        return steps
    }
}
