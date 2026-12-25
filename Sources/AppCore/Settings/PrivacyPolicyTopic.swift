import Foundation

/// 隐私政策必须讲到的主题（阶段 6 Task 7；阶段 5 购买与数据权利计划第 4 节的提议句、现有承诺、车道 I 只戴 Apple Watch 的读项）。
/// 测试逐个核对每个主题都有一节（`PrivacyPolicyContent.sections`），漏写一条就红。
public enum PrivacyPolicyTopic: String, Sendable, Equatable, CaseIterable {
    /// 简要说明：没有服务器、没有账户、只在这台 iPhone 上算与存；不发给开发者、无广告无统计无跟踪；只有本人操作才离开手机。
    case overview
    /// 从 Apple 健康读哪些（`HealthReadItem` 三种受众）；只读不写、不用于广告、可在健康 app 里关。
    case healthData
    /// Where nightly data comes from: Apple Watch through Apple Health, no other device or online service (public release is
    /// Apple-Watch-only, 23 October 2026; the WHOOP topics return with a later WHOOP release).
    case appleWatchOnly
    /// 数据存在哪：app 自己的存储（只有 app 与组件读）、排除 iCloud 备份；通知在本机生成、不用推送。
    case storage
    /// 加密导出是唯一的带出途径、只在本人要求时；运行报告先预览、不含健康数值与标识符；Apple 的崩溃共享。
    case backupsAndDiagnostics
    /// 购买与试用（第 4 节提议句）：Apple 处理，开发者看不到付款信息与 Apple ID，签名记录在手机上核对。
    case purchases
    /// 访问结束（第 4 节提议句，来源中立）：停同步与分析，已有数据留着、可导出可删除。
    case accessEnds
    /// What is different in a test version from TestFlight (25 December 2026): nothing to buy; Apple passes on crash reports, how often
    /// the app is opened and the tester's own feedback.
    case testVersions
    /// 删除（第 4 节提议句；R-P5-B11、B13）：删除全部数据、删 app 与钥匙串例外。
    case deletingData
    /// 一般健康口径（FDA general wellness）：不判断有没有健康问题；免责句另在页尾。
    case generalWellness
    /// 政策变更与联系方式。
    case changes
}
