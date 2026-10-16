import Foundation

/// 付费墙从哪里打开（阶段 6 第 3.5 节）：只影响「Not Now」是否出现、关闭后的去向与打开时滚到哪里。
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

    /// 有没有「Not Now」：只有引导的试用步（不试用也是一个选项，引导照样往下走，R-P6-20）。其余入口是弹出的付费墙，用关闭按钮收起；
    /// 锁定叠层本身没有「以后再说」——锁定时能做的只有试用、解锁、恢复，与照常可用的设置（R-P6-9）。
    public var offersNotNow: Bool {
        switch self {
        case .onboarding: true
        case .locked, .lockedIncluded, .settings, .sceneTap: false
        }
    }

    /// 打开后滚到包含哪些功能那一张表（只有锁定卡的「What's included」；样稿只在有试用项时滚，由视图判断）。
    public var scrollsToIncluded: Bool {
        self == .lockedIncluded
    }
}
