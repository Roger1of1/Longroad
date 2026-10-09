import AppCore
import Foundation

/// 设置购买节显示的状态（阶段 6 第 3.4 节）：试用中给到期日，已解锁，锁定给原因（与锁定叠层同一张表，`LockPresentation`），
/// 权益还没判定为 `pending`。
public enum PurchaseStatus: Sendable, Equatable {
    /// 本进程还没判定权益（冷启动 ≤ 5 s，R-P6-23）。
    case pending
    /// 试用中，到 `endsAt`（不含）为止。
    case trial(endsAt: Date)
    case unlocked
    case locked(LockReason)

    public init(entitlement state: EntitlementState?) {
        switch state {
        case nil:
            self = .pending
        case .trialActive(let until)?:
            self = .trial(endsAt: until)
        case .unlocked?:
            self = .unlocked
        case .trialAvailable?, .trialExpired?, .revoked?:
            // 锁定三种：原因与锁定叠层同一张表。
            self = LockPresentation.reason(for: state).map(PurchaseStatus.locked) ?? .pending
        }
    }

    /// 有没有开付费墙的按钮（锁定时「开始免费试用 / 解锁」，试用中「解锁」——试用期间也能提前买）。已解锁与未判定没有。
    public var offersPurchase: Bool {
        switch self {
        case .trial, .locked: true
        case .pending, .unlocked: false
        }
    }

    /// 有没有「恢复购买」（指南 3.1.1：付费墙、锁定叠层、设置三处都有）：除已解锁外都给，未判定也给——恢复不需要先知道状态。
    public var offersRestore: Bool {
        switch self {
        case .pending, .trial, .locked: true
        case .unlocked: false
        }
    }
}
