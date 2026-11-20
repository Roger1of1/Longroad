import Foundation

/// 为什么锁着（锁定叠层的标题与主按钮按它选；阶段 6 第 3.5 节; three tiers since 20 November 2026）。
///
/// 由 `EntitlementState` 求它的纯函数是 `LockPresentation.reason(for:)`。
public enum LockReason: Sendable, Equatable {
    /// Nothing bought yet (R-P5-B3: the way in is to start the yearly plan's free trial or choose a plan).
    case neverSubscribed
    /// The yearly plan's free trial ended and nothing renewed it.
    case trialEnded
    /// A paid subscription period ended and nothing renewed it (cancelled, or Apple could not charge after the grace period).
    case subscriptionEnded
    /// 购买被撤销（退款，R-P5-B4）。
    case refunded

    /// 锁定叠层与设置购买节的主按钮是不是「开始免费试用」（只有从没买过的人）；否则是「See plans」。两者都先开付费墙——
    /// the trial's terms are read on the paywall before Apple's sheet (guidelines 3.1.1, 3.1.2).
    public var offersTrial: Bool {
        switch self {
        case .neverSubscribed: true
        case .trialEnded, .subscriptionEnded, .refunded: false
        }
    }
}
