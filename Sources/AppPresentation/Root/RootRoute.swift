import Foundation

/// 根视图此刻画哪一支（阶段 6 第 3.1 节）。
public enum RootRoute: Sendable, Equatable {
    /// 组合根还没建好。
    case launching
    /// 组合根建不起来（App Group 缺失）：一句话 + 诊断信息，不崩。
    case startupFailed
    /// 首启引导（没走完，或删除全部数据之后同一进程回到这里，R-P5-B11）。
    case onboarding
    /// 满屏场景。
    case main
}
