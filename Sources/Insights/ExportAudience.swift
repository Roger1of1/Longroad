import Foundation

/// 导出的受众（按受众裁剪；医生版不含身体年龄）。rawValue 是契约（计划第 4.4 节的 doctor、coach、self）；`self` 是 Swift 关键字，
/// 用户自己这一档的 case 名叫 `personal`、rawValue 仍是 "self"（裁定 R-P7-57）。
public enum ExportAudience: String, Sendable, Codable, CaseIterable {
    case doctor
    case coach
    case personal = "self"
}
