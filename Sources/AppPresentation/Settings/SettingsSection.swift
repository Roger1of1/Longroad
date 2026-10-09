import AppCore
import Foundation

/// 设置根的节与顺序（阶段 6 第 3.4 节）：购买、连接（夜间数据、跨源提示、WHOOP、Apple 健康）、档案、画面与专注、通知、数据、关于。
///
/// 锁定时整个设置照常可用（裁定 R-P6-9：数据导出、导入、删除、诊断、方法页；隐私政策承诺导出与删除只凭本人操作、任何时候可做）：
/// 节的集合与顺序**不看权益**——`sections(for:)` 收权益只为把这条规则写成可测的函数，任何状态（含未判定）都给全部节。
public enum SettingsSection: String, Sendable, CaseIterable {
    case purchase
    case connections
    case you
    case sceneFocus
    case notifications
    case data
    case about

    public static func sections(for entitlement: EntitlementState?) -> [SettingsSection] {
        allCases
    }
}
