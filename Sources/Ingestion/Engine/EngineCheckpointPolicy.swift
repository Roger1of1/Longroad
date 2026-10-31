import Foundation

/// 检查点留在哪些下标上（审查第三步 S1 第 1 条）。下标都是绝对周期序号，`target` 是这次运行的目标行。
///
/// 一次运行（目标 T）结束后保留的集合 = **密集段** {T−4, …, T−1} ∪ **稀疏段** {i ∈ [T−28, T−5] : i mod 7 = 0}，至多 8 行。
/// 下一次运行（目标 T+1，上次的 lastDayIndex = T）要的检查点是「最后处理的行 ≤ c−1」，c = 最早变化所在的行：
/// - **每天早上 N−1 闭合与它的 Apple 日聚合首次落库**：c = T → 要 ≤ T−1，密集段的第一份就是（任务书「lastDayIndex−1」）。
///   这是 WHOOP 模型下「正常的一天」，续跑只推进两天（T、T+1）。
/// - **48 小时回看窗里的睡眠编辑**：回看起点 = (T+1).start − 48 h；周期名义 24 h 时它落在 T−1 行，入睡提前到 22 点、
///   醒得早的几天周期会短到 20 h 上下，再算上 `DayBoundary.onsetTolerance` 的 30 分钟，最早会碰到 T−2 行 → 要 ≤ T−3。
///   密集段留到 T−4，比这再多一行余量。
/// - **追赶补拉 recovery**（`CatchUpPlanner.unscoredLookbackDays` = 14 天）与更早的周期修改：稀疏段每 7 行一份、回看 28 行，
///   保证 14 天窗之前一周内必有一份（续跑至多多推进 7 天）；更早的变化（导入、离开 app 很久之后的分页追赶从旧检查点之后起）
///   要么落在离开前那次运行留下的检查点之后（它们在离开期间原样保留），要么退回全量。
/// - **月经周期的变化**（阶段 7 Task 12，裁定 R-P7-21）：最早受影响夜 = 变化的输入日所在的行（as-of 相位）。当天登记的开始只影响目标这一夜
///   （不必续跑）；晚 1–3 天登记（回放实验室的登记行为，`LoggingBehavior`）的开始在 T−3…T−1，要 ≤ T−4 的检查点——密集段正好够；
///   补登几周前的一次开始落在稀疏段；更早的（补登几个月前的记录、改生殖区间的开始日）退回全量重放。所以保留集不因它加深。
/// 稀疏段在日常续跑里不额外计算：第 i 行（i mod 7 = 0）当初作为某次运行的 T−1 被密集段记下，离开密集段时因为 i mod 7 = 0
/// 而留下。全量重放一次记齐整个保留集（`replayCaptureIndices`）：重放断在最早的保留下标（T−28 附近）、其后逐日单独推进。
/// 实测（三年数据、release、M 系列 Mac）比只记密集段多约 3 ms（暖备忘全量重放 0.232 → 0.235 s），换来重放之后立刻有完整的
/// 稀疏段——否则重放后一周内 5 天以前的修改都只能再全量一次。Since 31 October 2026 the replay does not stop: one loop copies
/// the snapshot at each retained index (`EngineRunner.replay(…capturingAt:)`), so the capture costs only the copies.
enum EngineCheckpointPolicy {
    /// 检查点行 `featureKey` 的前缀；完整键 = 前缀 + 十进制下标。
    static let featureKeyPrefix = "_checkpoint."
    /// 密集段深度：T−1 … T−denseDepth。
    static let denseDepth = 4
    /// 稀疏段步长与回看深度。
    static let sparseStride = 7
    static let sparseDepth = 28

    static func featureKey(dayIndex: Int) -> String {
        "\(featureKeyPrefix)\(dayIndex)"
    }

    /// 从 `featureKey` 解出下标；不是本组的键或解不出非负整数时 nil。
    static func dayIndex(featureKey: String) -> Int? {
        guard featureKey.hasPrefix(featureKeyPrefix), let index = Int(featureKey.dropFirst(featureKeyPrefix.count)),
              index >= 0 else { return nil }
        return index
    }

    /// 目标 T 的运行结束后应当保留的下标（都 < T、≥ 0）。
    static func retainedIndices(target: Int) -> Set<Int> {
        var indices = Set<Int>()
        for depth in 1...denseDepth where target - depth >= 0 {
            indices.insert(target - depth)
        }
        let sparseLower = max(0, target - sparseDepth)
        let sparseUpper = target - denseDepth - 1
        if sparseLower <= sparseUpper {
            for index in sparseLower...sparseUpper where index % sparseStride == 0 {
                indices.insert(index)
            }
        }
        return indices
    }

    /// 全量重放顺路记下的下标：整个保留集（见类型注释最后一段）。
    static func replayCaptureIndices(target: Int) -> Set<Int> {
        retainedIndices(target: target)
    }
}
