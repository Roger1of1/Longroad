import Foundation

/// 首次启动的走法（规格 10.7）。纯函数：给当前一步与已知事实，出下一步。
///
/// - 顺序固定：WHOOP → HealthKit → 档案 → WHOOP 步数写入提示 → 通知 → 最后一屏。
/// - 「WHOOP 步数写入」一步只在 HealthKit 里检测到 WHOOP 来源的步数时出现（规格 10.7「检测到 `com.whoop.iphone` 来源的
///   `stepCount` 时在此提示」）；没检测到（或还读不到）就跳过，设置页另有同一提示。
/// - 每一步都可以先跳过（「稍后」），后面在设置页补做：个人自用的 app 不拿引导卡人。
public enum OnboardingFlow {

    public static let first: OnboardingStep = .whoop

    /// 下一步；最后一屏之后为 nil（引导结束）。
    public static func next(after step: OnboardingStep, hasWhoopStepWrites: Bool) -> OnboardingStep? {
        switch step {
        case .whoop: .health
        case .health: .profile
        case .profile: hasWhoopStepWrites ? .whoopWrites : .notifications
        case .whoopWrites: .notifications
        case .notifications: .finale
        case .finale: nil
        }
    }

    /// 实际会走的步骤序列（引导顶部的进度点用）。
    public static func steps(hasWhoopStepWrites: Bool) -> [OnboardingStep] {
        var steps: [OnboardingStep] = [first]
        while let last = steps.last, let next = next(after: last, hasWhoopStepWrites: hasWhoopStepWrites) {
            steps.append(next)
        }
        return steps
    }
}
