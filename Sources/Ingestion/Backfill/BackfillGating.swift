import Foundation

/// 结算编排器问回填的唯一一件事：此刻要不要挡住追赶与补拉（生产是 `BackfillService`；测试注入固定答复）。
///
/// 回填进行中（或还没判定过、判定为需要）时，`CatchUpPlanner` 的分页追赶与 recovery 补拉拉的正是回填要拉的同一段历史，
/// 两边一起拉只是重复请求；回填完成或不需要之后，日常路径照旧。
public protocol BackfillGating: Sendable {
    func blocksCatchUp() async -> Bool
}
