#if DEBUG
import AppCore
import Foundation

/// 调试页一次读到的全部内容（仅 DEBUG 构建；`docs/field-validation.md` 第 0 项的工具）。
struct DebugReport: Sendable {
    let generatedAt: Date
    let whoopState: WhoopConnectionState
    /// 首次启动回填（规格 11.3）的一行状态：进行中 x/90、已完成、停下的原因。
    let backfill: DebugRow
    let settlement: [DebugRow]
    let scene: [DebugRow]
    let cycleModel: [DebugRow]
    let reloads: [DebugRow]
    let events: [DebugEventRow]
    /// 读库失败的说明；nil = 全部读到。
    let failure: String?
}
#endif
