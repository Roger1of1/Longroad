import Foundation

/// 付费墙从哪里打开（阶段 6 第 3.5 节）。The offer and the purchase do not depend on it; it only decides whether the sheet opens
/// scrolled to what is included (`scrollsToIncluded`). Only the onboarding trial step offers "Not now"
/// (`OnboardingModel.offersNotNow`, R-P6-20); every other entry is a sheet closed with its close button, and the locked card has
/// no "later" of its own (R-P6-9).
public enum PaywallEntryPoint: Sendable {
    /// 引导的试用步。
    case onboarding
    /// 锁定卡的主按钮（「Start free trial」/「Unlock」）。
    case locked
    /// 锁定卡的「What's included」：付费墙打开后滚到包含哪些功能那一张表（样稿 unlock-settings-methods `data-scroll="inc"`）。
    case lockedIncluded
    /// 设置的购买节。
    case settings
    /// 锁定时单击场景。
    case sceneTap

    /// 打开后滚到包含哪些功能那一张表（只有锁定卡的「What's included」；样稿只在有试用项时滚，由视图判断）。
    public var scrollsToIncluded: Bool {
        self == .lockedIncluded
    }
}
