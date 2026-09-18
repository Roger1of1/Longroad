import Foundation
import VitalsCore

/// 规格 7.1 的滞后稳健基线。纯函数，不持状态，同一输入两次调用结果相同。
///
/// 不用 DLM 残差的原因（规格 7.1，Miller 2020）：基线刻意滞后一周，免得被发病早期的抬升吸收。
public enum RobustBaseline {

    /// 第 t−21 至 t−7 夜。皮温先做 60 日去趋势（逐值减去各自当天的 60 日滚动中位数）。有效夜 <10 返回 nil。
    ///
    /// - 窗口按下标取闭区间 `rows[t−21...t−7]`，共 15 个下标。规格 7.1 写「共 14 夜」是近似说法，以下标为准（骨架 R-1-3）。
    /// - t 越界或 t−21 < 0（历史不足，窗口不完整）返回 nil，不截断窗口（R-7-2）。
    /// - 第 i 行可用 ⟺ `rows[i].isScored` 且有效标签与 `EngineParameters.Baseline.excludedLabels` 无交集，
    ///   有效标签 = `rows[i].labels ∪ {labelOverrides[i]}`。急性层的事后改标（R1 次夜确认、R3 撤销，R-8-4）
    ///   累积在 `EngineSnapshot.relabels`，由 `EngineRunner` 作为 `labelOverrides` 传入，因为 `rows` 本身不可变。
    ///   TRAINING / LATE / WEEKEND 夜照常进窗——它们由 R0 调阈处理，不是基线的事。
    /// - `validNights` 是窗内可用行数（行级，与各通道观测是否为 nil 无关，R-7-2）。
    /// - 每通道独立：取可用行里该通道非 nil 的值；个数 < `minimumValidNights`（10）的通道不入字典；
    ///   MAD = 0 的通道也不入字典（常数序列没有尺度，z 无定义）。所有通道都不入字典时返回 nil，
    ///   因此 `validNights < 10` 必然返回 nil。
    /// - 第 t 行自身的观测直接取原始值，不看它的标签与 isScored（Task 1 的行构建器已按 SCORED 门控清晨字段）；
    ///   当夜该不该被信任是急性层的判定。观测为 nil 的通道不进 `z`，但 `median` / `mad` 照常给出。
    /// - 皮温分支见 `skinTempBaseline`：与其余三通道共用 `assess` 的窗口/标签/z 公式骨架，只有
    ///   `channelBaseline` 内部单通道的 median/MAD 计算方式不同。
    public static func assess(
        rows: [FeatureRow],
        at t: Int,
        labelOverrides: [Int: ContextLabel] = [:]
    ) -> BaselineAssessment? {
        guard rows.indices.contains(t) else { return nil }
        let windowStart = t - EngineParameters.Baseline.lagStartDays
        let windowEnd = t - EngineParameters.Baseline.lagEndDays
        guard windowStart >= 0 else { return nil }

        let window = windowStart...windowEnd
        let validNights = window.filter { isEligible(rows, at: $0, overrides: labelOverrides) }.count

        var z: [AcuteChannel: Double] = [:]
        var medians: [AcuteChannel: Double] = [:]
        var mads: [AcuteChannel: Double] = [:]

        // 按 CaseIterable 固定顺序遍历；结果只写字典值，不依赖任何 Dictionary 遍历顺序。
        for channel in AcuteChannel.allCases {
            guard let baseline = channelBaseline(
                channel, rows: rows, window: window, at: t, overrides: labelOverrides
            ) else { continue }
            medians[channel] = baseline.median
            mads[channel] = baseline.mad
            if let x = channel.value(in: rows[t]) {
                // 规格 7.1：z_t = (x_t − median) / (1.4826 × MAD)。lnRMSSD 不翻转符号，下游 R1 用 z ≤ −2 判定。
                z[channel] = (x - baseline.median) / (EngineParameters.Baseline.madToSigma * baseline.mad)
            }
        }

        guard !medians.isEmpty else { return nil }
        return BaselineAssessment(z: z, median: medians, mad: mads, validNights: validNights)
    }

    // MARK: - 内部：窗口与标签

    /// 第 i 行是否可用于基线与趋势：已打分，且有效标签（自带 ∪ 覆盖）与 `excludedLabels` 无交集。
    private static func isEligible(_ rows: [FeatureRow], at i: Int, overrides: [Int: ContextLabel]) -> Bool {
        let row = rows[i]
        guard row.isScored else { return false }
        var labels = row.labels
        if let override = overrides[i] {
            labels.insert(override)
        }
        return labels.isDisjoint(with: EngineParameters.Baseline.excludedLabels)
    }

    /// `indices` 内该通道的有效值，保持下标顺序。
    private static func eligibleValues(
        _ channel: AcuteChannel,
        rows: [FeatureRow],
        indices: ClosedRange<Int>,
        overrides: [Int: ContextLabel]
    ) -> [Double] {
        indices.compactMap { i in
            isEligible(rows, at: i, overrides: overrides) ? channel.value(in: rows[i]) : nil
        }
    }

    // MARK: - 内部：单通道 median/MAD

    /// 单通道的窗口 median 与 MAD。皮温走独立的去趋势分支（`skinTempBaseline`）。
    private static func channelBaseline(
        _ channel: AcuteChannel,
        rows: [FeatureRow],
        window: ClosedRange<Int>,
        at t: Int,
        overrides: [Int: ContextLabel]
    ) -> (median: Double, mad: Double)? {
        if channel == .skinTemp {
            return skinTempBaseline(rows: rows, window: window, at: t, overrides: overrides)
        }
        let raw = eligibleValues(channel, rows: rows, indices: window, overrides: overrides)
        guard raw.count >= EngineParameters.Baseline.minimumValidNights else { return nil }
        guard let median = DeterministicStats.median(raw),
              let mad = DeterministicStats.mad(raw, center: median),
              mad > 0
        else { return nil }   // MAD = 0：常数序列没有尺度，z 无定义，通道缺席
        return (median: median, mad: mad)
    }

    /// 皮温分支（规格 7.1「先做 60 日去趋势」；起草期审查发现 1 的修正）：**逐值**去趋势，
    /// 不是把整窗减同一个常数。窗内第 i 夜的去趋势值 = `skin(i) − trend(i)`，`trend(i)` 是
    /// 第 i 天自己的 60 日滚动中位数（`rollingMedian(endingAt: i)`）；x_t 同理减 `trend(t)`。
    /// 这样 MAD 才真正吃到去趋势的效果——整窗减同一个常数不改变 MAD，等于没去趋势（发现 1 已复算证实）。
    ///
    /// 窗内某夜的 `trend(i)` 若因历史不足 `skinTempTrendMinimumValidNights`（14）而算不出，
    /// 该夜整体从去趋势样本里剔除（不是整个通道缺席）；`trend(t)` 算不出则整个皮温通道缺席
    /// （报告的 median 需要把 t 时刻的趋势加回去，没有它无法给出与原始单位一致的 median）。
    /// 去趋势后的样本数仍需 ≥ `minimumValidNights`（10，与其他通道同一个门槛，不是趋势专用的 14）。
    ///
    /// `median` 报告值 = `median(去趋势样本) + trend(t)`，与原始 skinTemp 同单位，
    /// 使 `assess` 里「四通道统一的 z 公式」不需要为皮温另开分支。
    ///
    /// 关于 `trendAtT` 的 guard（审查发现 6）：`t−21...t−7` 这 15 夜永远是 `[t−59,t]`（`trend(t)`
    /// 的窗口）的子集（`t−21 ≥ t−59` 且 `t−7 ≤ t` 恒成立），所以只要这 15 夜里有 ≥14 夜皮温有效，
    /// `trend(t)` 自己也至少看到这 14 夜，必然也能算出来——`trendAtT` 不可能在「窗内各夜都够」时单独
    /// 失败。这不是没测到，是这个 guard 在当前算法结构下本来就不可能被「窗内够、t 自己不够」的场景
    /// 触发；它仍然必须写在这里，因为窗内 <14 时（多在冷启动早期）`trend(t)` 也会不足，此时确实要靠
    /// 它整体短路掉整个通道（否则 `median` 无法把趋势加回原始单位）。
    private static func skinTempBaseline(
        rows: [FeatureRow],
        window: ClosedRange<Int>,
        at t: Int,
        overrides: [Int: ContextLabel]
    ) -> (median: Double, mad: Double)? {
        guard let trendAtT = rollingMedian(rows: rows, endingAt: t, overrides: overrides) else { return nil }

        let detrended: [Double] = window.compactMap { i in
            guard isEligible(rows, at: i, overrides: overrides),
                  let x = AcuteChannel.skinTemp.value(in: rows[i]),
                  let trendAtI = rollingMedian(rows: rows, endingAt: i, overrides: overrides)
            else { return nil }
            return x - trendAtI
        }
        guard detrended.count >= EngineParameters.Baseline.minimumValidNights,
              let median = DeterministicStats.median(detrended),
              let mad = DeterministicStats.mad(detrended, center: median),
              mad > 0
        else { return nil }
        return (median: median + trendAtT, mad: mad)
    }

    /// 皮温某一天的 60 日趋势：`rows[max(0, end−59)...end]` 内有效皮温值的中位数，60 个下标
    /// （起草期审查发现 2：不是 61——`skinTempDetrendWindowDays` 是窗口**长度**，起点该是
    /// `end − (长度 − 1)`，草稿误写成 `end − 长度` 多取了一天）。有效值 < `skinTempTrendMinimumValidNights`
    /// （14）返回 nil；历史不足 60 天时截断到 0 而不返回 nil：急性规则第 5 周（≥28 夜）就要启用，
    /// 若等满 60 天，皮温通道会白白缺席一个月；中位数对窗长本身不敏感，质量由 14 个有效值的下限保证。
    ///
    /// 不标 `private`（对照 `DeterministicStats.betaContinuedFraction` 的先例）：60 个下标这件事
    /// 经全窗中位数是稳健统计量，单点边界差异经常被中位数吸收（审查发现 3 的复算：`assess()` 端到端
    /// 黑盒去测窗口是 59/60/61，很多夹具下三者结果在 1e-9 容差内无法区分），只有绕过 `assess()`
    /// 直接调用本函数、配合纯线性序列（中位数是奇偶两种公式，59/61 是单值、60 是两值平均，精确相差
    /// 半步）才能把窗长本身从「有效值门槛」「逐值去趋势」等其余逻辑里摘出来单独钉住，
    /// 见 `RobustBaselineTests.rollingMedianWindowIsSixtyIndices`。
    static func rollingMedian(
        rows: [FeatureRow],
        endingAt end: Int,
        overrides: [Int: ContextLabel]
    ) -> Double? {
        let start = max(0, end - (EngineParameters.Baseline.skinTempDetrendWindowDays - 1))
        let values = eligibleValues(.skinTemp, rows: rows, indices: start...end, overrides: overrides)
        guard values.count >= EngineParameters.Baseline.skinTempTrendMinimumValidNights else { return nil }
        return DeterministicStats.median(values)
    }
}
