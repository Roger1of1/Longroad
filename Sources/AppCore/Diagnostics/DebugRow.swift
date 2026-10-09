import Foundation

/// 调试页的一行「名称 — 值」（仅 DEBUG 构建的调试页用；实机验证第 0 项的工具）。
/// 调试页不受「无数字原则」约束：它是开发者核对数据的地方，不是 app 屏。
public struct DebugRow: Sendable, Equatable, Identifiable {
    public let label: String
    public let value: String
    /// 核对项的判定：nil = 只是展示；true / false = 这一条与预期一致 / 不一致（调试页标颜色）。
    public let verdict: Bool?

    public var id: String { label }

    public init(label: String, value: String, verdict: Bool? = nil) {
        self.label = label
        self.value = value
        self.verdict = verdict
    }
}
