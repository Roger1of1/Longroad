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
    /// - 第 i 行可用 ⟺ `rows[i].isDetectorEligible`（已打分且非 `user_calibrating`，规格 5.7；阶段 3 Task 2 之前只看 isScored）
    ///   且有效标签与 `EngineParameters.Baseline.excludedLabels` 无交集，有效标签 = `rows[i].labels ∪ {labelOverrides[i]}`。
    ///   急性层的事后改标（R1 次夜确认、R3 撤销，R-8-4）累积在 `EngineSnapshot.relabels`，由 `EngineRunner` 作为
    ///   `labelOverrides` 传入，因为 `rows` 本身不可变。
    ///   TRAINING / LATE / WEEKEND / LUTEAL 夜照常进窗——它们由 R0 调阈处理，不是基线的事。
    /// - `validNights` 是窗内可用行数（行级，与各通道观测是否为 nil 无关，R-7-2）。分层窗生效时是分层窗内的可用行数。
    /// - 每通道独立：取可用行里该通道非 nil 的值；个数 < `minimumValidNights`（10）的通道不入字典；
    ///   MAD = 0 的通道也不入字典（常数序列没有尺度，z 无定义）。所有通道都不入字典时返回 nil，
    ///   因此 `validNights < 10` 必然返回 nil。
    /// - 第 t 行自身的观测直接取原始值，不看它的标签（Task 1 的行构建器已按 SCORED 门控清晨字段）；
    ///   当夜该不该被信任是急性层的判定。但第 t 行 `!isDetectorEligible`（校准夜）时 `z` 为空——规格 5.7 校准夜
    ///   不进任何检测器，z 是检测器的残差；`median` / `mad` 照常给出。观测为 nil 的通道同样不进 `z`。
    /// - 皮温分支见 `skinTempBaseline`：与其余三通道共用 `assess` 的窗口/标签/z 公式骨架，只有
    ///   `channelBaseline` 内部单通道的 median/MAD 计算方式不同。
    ///
    /// 不带 `options` 的调用等于 `BaselineOptions.standard`（2.0.0 的行为，现有测试与男性档案走这一条）。
    public static func assess(
        rows: [FeatureRow],
        at t: Int,
        labelOverrides: [Int: ContextLabel] = [:]
    ) -> BaselineAssessment? {
        assess(rows: rows, at: t, labelOverrides: labelOverrides, options: .standard)
    }

    /// 带档案选项的版本（阶段 3 Task 2）。在上面规则之上：
    /// - **黄体期分层**（`options.stratifyByLuteal` 且第 t 行有效标签含 LUTEAL）：窗改为
    ///   `rows[max(0, t−49)...t−7]` 里同为 LUTEAL 且可用的夜；≥ `lutealMinimumValidNights`（10）夜用分层窗，
    ///   否则退回标准窗（R0 对 LUTEAL 夜 ×1.5 兜底）。标准窗仍要求 t−21 ≥ 0（R-7-2），分层窗起点截到 0
    ///   （理由见 `EngineParameters.Baseline.lutealWindowStartDays`）。皮温的 60 日趋势不分层——趋势是背景漂移，
    ///   两个相位都在里面才是「趋势」。
    /// - **相位偏移**（`options.lutealOffsets`，阶段 7 Task 12）：窗里的黄体夜与黄体当夜先扣偏移（位置与刻度都在扣后的值上算）；
    ///   当夜是黄体夜时 `median` 报告「扣后的中位 + 偏移」，z = (x − median) / 刻度 因此等于扣后的 z。
    /// - **皮温下限**：皮温通道 z 的分母 = `max(1.4826 × MAD, options.skinTempScaleFloor)`。`mad` 字典仍报原始 MAD。
    /// - **通道子集**：只算 `options.channels` 里的通道；其它通道不进任何字典，也不做任何计算（校准重算只要 RHR）。
    /// - **硬件更换下界**（阶段 4 Task 4，规格 5.7）：`rows[t − hardwareChangeLookbackDays ... t]` 里有 `hardwareChanged` 的行时，
    ///   取最晚的一行 c（`HardwareChangeFloor`），下标 < c 的夜一律不可用——标准窗、分层窗、皮温 60 日趋势窗都一样。c 落在
    ///   (t−7, t] 时窗里没有可用夜，返回 nil；c 之后凑满 10 个可用夜（t ≥ c + 16）才恢复。窗口长度与「t−21 ≥ 0」的判定不变。
    public static func assess(
        rows: [FeatureRow],
        at t: Int,
        labelOverrides: [Int: ContextLabel] = [:],
        options: BaselineOptions
    ) -> BaselineAssessment? {
        assess(rows: rows, at: t, labelOverrides: labelOverrides, options: options, scale: .mad15)
    }

    /// 带刻度参数的版本（阶段 7 Task 10，`AcuteTuning`）。在上面规则之上：
    /// - **刻度来源**（`scale.source`）：`.mad15` 即上面的 1.4826 × MAD（窗与分层照旧）。`.qnClean(s, e, m)`：分母改用
    ///   `rows[max(0, t−s)...t−e]` 里**干净**夜——可用（检测器可用、有效标签不含基线剔除集、不早于硬件更换下界）且不在
    ///   `scale.acuteActiveDays` 里——该通道值的 `QnScale.qn`（皮温取各夜逐值去趋势后的值）；干净值 < m 个或 Qn 无定义（0）时
    ///   该通道退回 1.4826 × MAD。位置（中位）与通道是否在字典里的规则都不变（仍由 15 夜窗决定）。
    /// - **下限**（`scale.floors`）：分母 = max(刻度, 女性皮温下限, 该通道下限)。
    /// - **辅助通道**（`scale.auxiliary`）：同一窗、同一刻度来源（无下限）给 `auxiliaryZ` / `auxiliaryMedian`。
    /// - 硬件更换下界的回看随干净窗加长（`hardwareChangeLookback(for:)`）。
    /// `scale` 为 `.mad15`（无下限、无辅助通道）时与改动前逐位相同：同一段代码、同一串浮点运算。That "original path"
    /// (`BaselineScale.isTask10Legacy`) is the lab's and `AcuteTuning.legacy`'s only: production sets floors (ModelEngine 2.14.0)
    /// and takes the general path.
    public static func assess(
        rows: [FeatureRow],
        at t: Int,
        labelOverrides: [Int: ContextLabel] = [:],
        options: BaselineOptions,
        scale: BaselineScale
    ) -> BaselineAssessment? {
        guard rows.indices.contains(t) else { return nil }
        let windowStart = t - EngineParameters.Baseline.lagStartDays
        guard windowStart >= 0 else { return nil }
        let isTask10Legacy = scale.isTask10Legacy
        let floor = HardwareChangeFloor.index(
            rows: rows, at: t, lookback: isTask10Legacy ? hardwareChangeLookbackDays : hardwareChangeLookback(for: scale.source)
        )

        let window = lutealWindow(rows: rows, at: t, overrides: labelOverrides, options: options, floor: floor)
            ?? standardWindow(rows: rows, at: t, overrides: labelOverrides, floor: floor, fallbackStart: scale.fallbackWindowStart)
        let validNights = window.count
        // 第 t 行是校准夜时不给 z（规格 5.7）；median / mad 照常。
        let today: FeatureRow? = rows[t].isDetectorEligible ? rows[t] : nil
        // Qn 干净窗（阶段 7 Task 10）：只在 `.qnClean` 时有；nil = 15 夜 MAD。
        let clean = isTask10Legacy ? nil : CleanWindow(rows: rows, at: t, overrides: labelOverrides, scale: scale, floor: floor)

        var z: [AcuteChannel: Double] = [:]
        var medians: [AcuteChannel: Double] = [:]
        var mads: [AcuteChannel: Double] = [:]
        var qnChannels: Set<AcuteChannel> = []
        var floorBound: Set<AcuteChannel> = []
        // 相位偏移（阶段 7 Task 12）：当夜是黄体夜时报告的中位 = 扣后的中位 + 偏移（见 `BaselineOptions.lutealOffsets`）。
        let todayOffsets = options.lutealOffsets.flatMap { offsets in
            effectiveLabels(rows, at: t, overrides: labelOverrides).contains(.luteal) ? offsets : nil
        }

        // 按 CaseIterable 固定顺序遍历；结果只写字典值，不依赖任何 Dictionary 遍历顺序。
        for channel in AcuteChannel.allCases where options.channels.contains(channel) {
            guard var baseline = channelBaseline(
                channel, rows: rows, window: window, at: t, overrides: labelOverrides, floor: floor, offsets: options.lutealOffsets
            ) else { continue }
            if let todayOffsets {
                baseline.median += todayOffsets.offset(for: channel)
            }
            medians[channel] = baseline.median
            mads[channel] = baseline.mad
            if let today, let x = channel.value(in: today) {
                // 规格 7.1：z_t = (x_t − median) / (1.4826 × MAD)。lnRMSSD 不翻转符号，下游 R1 用 z ≤ −2 判定。
                // 女性皮温：分母不低于 skinTempScaleFloor（0.3 °C）。阶段 7 Task 10：刻度可换成干净窗 Qn，再不低于该通道下限。
                var denominator = EngineParameters.Baseline.madToSigma * baseline.mad
                if let qn = clean?.qn(channel) {
                    denominator = qn
                    qnChannels.insert(channel)
                }
                let sourceScale = denominator
                if channel == .skinTemp {
                    denominator = max(denominator, options.skinTempScaleFloor)
                }
                if let channelFloor = scale.floors[channel] {
                    denominator = max(denominator, channelFloor)
                }
                if !isTask10Legacy, denominator > sourceScale {
                    floorBound.insert(channel)
                }
                z[channel] = (x - baseline.median) / denominator
            }
        }

        var auxiliaryZ: [AuxiliaryChannel: Double] = [:]
        var auxiliaryMedians: [AuxiliaryChannel: Double] = [:]
        for channel in AuxiliaryChannel.allCases where scale.auxiliary.contains(channel) {
            let raw = window.compactMap { channel.value(in: rows[$0]) }
            guard raw.count >= EngineParameters.Baseline.minimumValidNights,
                  let median = DeterministicStats.median(raw),
                  let mad = DeterministicStats.mad(raw, center: median),
                  mad > 0
            else { continue }
            auxiliaryMedians[channel] = median
            if let today, let x = channel.value(in: today) {
                var denominator = clean?.qn(channel) ?? EngineParameters.Baseline.madToSigma * mad
                // 阶段 7 Task 13：白天零步心率的分母下限 1.5 bpm（另两个通道没有下限，逐位不变）。
                if let floor = channel.scaleFloor {
                    denominator = max(denominator, floor)
                }
                auxiliaryZ[channel] = (x - median) / denominator
            }
        }

        guard !medians.isEmpty else { return nil }
        return BaselineAssessment(
            z: z, median: medians, mad: mads, validNights: validNights, auxiliaryZ: auxiliaryZ, auxiliaryMedian: auxiliaryMedians,
            qnChannels: qnChannels, floorBoundChannels: floorBound
        )
    }

    /// `assess` 从 t 往回会读到的最远距离：分层窗起点 t−49 那一夜的皮温 60 日趋势窗起点 t−49−59（标准窗 t−21 的趋势窗只到 t−80，
    /// 当夜的趋势窗到 t−59，都在其内）。硬件更换下界只在这段里找——更早的更换行比任何会被读到的夜都早，设不设下界结果相同。
    static let hardwareChangeLookbackDays =
        EngineParameters.Baseline.lutealWindowStartDays + EngineParameters.Baseline.skinTempDetrendWindowDays - 1

    /// 带刻度来源的回看：Qn 干净窗起点 t−s 那一夜的皮温趋势窗起点 t−s−59，与上面的 108 取大。
    static func hardwareChangeLookback(for source: AcuteTuning.ScaleSource) -> Int {
        guard case .qnClean(let windowStart, _, _) = source else { return hardwareChangeLookbackDays }
        return max(hardwareChangeLookbackDays, windowStart + EngineParameters.Baseline.skinTempDetrendWindowDays - 1)
    }

    // MARK: - 内部：Qn 干净窗（阶段 7 Task 10）

    /// `rows[max(0, t−s)...t−e]` 里可用（与基线窗同一判定：检测器可用、有效标签不含剔除集、不早于硬件更换下界）且不在
    /// `acuteActiveDays` 里的夜，升序。某通道的 Qn = 这些夜里该通道非 nil 值（皮温：逐值减去各夜自己的 60 日趋势）的 `QnScale.qn`；
    /// 值 < 最少夜数或 Qn 无定义 → nil（调用方退回 15 夜 MAD）。
    private struct CleanWindow {
        let rows: [FeatureRow]
        let overrides: [Int: ContextLabel]
        let floor: Int
        let indices: [Int]
        let minimumNights: Int

        init?(rows: [FeatureRow], at t: Int, overrides: [Int: ContextLabel], scale: BaselineScale, floor: Int) {
            guard case .qnClean(let windowStart, let windowEnd, let minimumNights) = scale.source else { return nil }
            self.rows = rows
            self.overrides = overrides
            self.floor = floor
            self.minimumNights = minimumNights
            let lower = max(0, t - windowStart)
            let upper = t - windowEnd
            indices = lower <= upper
                ? (lower...upper).filter { index in
                    RobustBaseline.isEligible(rows, at: index, overrides: overrides, floor: floor)
                        && !scale.acuteActiveDays.contains(index)
                }
                : []
        }

        func qn(_ channel: AcuteChannel) -> Double? {
            var values: [Double] = []
            values.reserveCapacity(indices.count)
            if channel == .skinTemp {
                var trend = SkinTempTrend(rows: rows, overrides: overrides, floor: floor)
                for index in indices {
                    guard let x = AcuteChannel.skinTemp.value(in: rows[index]), let trendAtIndex = trend.median(endingAt: index) else {
                        continue
                    }
                    values.append(x - trendAtIndex)
                }
            } else {
                for index in indices {
                    if let x = channel.value(in: rows[index]) {
                        values.append(x)
                    }
                }
            }
            return scale(of: values)
        }

        func qn(_ channel: AuxiliaryChannel) -> Double? {
            scale(of: indices.compactMap { channel.value(in: rows[$0]) })
        }

        private func scale(of values: [Double]) -> Double? {
            guard values.count >= minimumNights else { return nil }
            return QnScale.qn(values)
        }
    }

    // MARK: - 内部：窗口与标签

    /// 第 i 行的有效标签 = 自带 ∪ 覆盖（R-8-4）。
    private static func effectiveLabels(_ rows: [FeatureRow], at i: Int, overrides: [Int: ContextLabel]) -> Set<ContextLabel> {
        rows[i].effectiveLabels(relabel: overrides[i])
    }

    /// The rule below, public for Insights' bands (`BandCalculator`, engines review E10, 8 November 2026): row `i` may enter the
    /// lagged baseline and the skin-temperature trend. With no overrides and floor 0, a detector-eligible row whose labels are
    /// clear of `EngineParameters.Baseline.excludedLabels`.
    public static func isBaselineEligible(
        rows: [FeatureRow], at i: Int, overrides: [Int: ContextLabel] = [:], floor: Int = 0
    ) -> Bool {
        isEligible(rows, at: i, overrides: overrides, floor: floor)
    }

    /// 第 i 行是否可用于基线与趋势：不早于硬件更换下界 `floor`（阶段 4 Task 4；0 = 不设），检测器可用（已打分且非校准，
    /// 规格 5.7），且有效标签与 `excludedLabels` 无交集。
    private static func isEligible(_ rows: [FeatureRow], at i: Int, overrides: [Int: ContextLabel], floor: Int) -> Bool {
        guard i >= floor, rows[i].isDetectorEligible else { return false }
        return effectiveLabels(rows, at: i, overrides: overrides).isDisjoint(with: EngineParameters.Baseline.excludedLabels)
    }

    /// The standard window's eligible rows t−21…t−7, ascending. With `fallbackStart` (the Apple acute-gap candidates' C5, Stage A, lab
    /// only; nil in production) a window with fewer than `minimumValidNights` eligible rows is replaced by rows
    /// max(0, t − fallbackStart)…t−7: every channel then reads the longer window with the same median, MAD, floors and per-channel
    /// minimum (the `t − 21 ≥ 0` history rule is unchanged). The luteal window, when it applies, still comes first.
    private static func standardWindow(
        rows: [FeatureRow], at t: Int, overrides: [Int: ContextLabel], floor: Int, fallbackStart: Int?
    ) -> [Int] {
        let windowStart = t - EngineParameters.Baseline.lagStartDays
        let windowEnd = t - EngineParameters.Baseline.lagEndDays
        let standard = (windowStart...windowEnd).filter { isEligible(rows, at: $0, overrides: overrides, floor: floor) }
        guard let fallbackStart, standard.count < EngineParameters.Baseline.minimumValidNights else { return standard }
        return (max(0, t - fallbackStart)...windowEnd).filter { isEligible(rows, at: $0, overrides: overrides, floor: floor) }
    }

    /// 黄体期分层窗（阶段 3 Task 2）：分层开启且第 t 夜带 LUTEAL 时，`rows[max(0, t−49)...t−7]` 里同为 LUTEAL 的可用夜
    /// （升序下标）；不足 10 夜或不适用返回 nil（调用方退回标准窗）。
    private static func lutealWindow(
        rows: [FeatureRow], at t: Int, overrides: [Int: ContextLabel], options: BaselineOptions, floor: Int
    ) -> [Int]? {
        guard options.stratifyByLuteal,
              effectiveLabels(rows, at: t, overrides: overrides).contains(.luteal) else { return nil }
        let start = max(0, t - EngineParameters.Baseline.lutealWindowStartDays)
        let end = t - EngineParameters.Baseline.lagEndDays
        guard start <= end else { return nil }
        let nights = (start...end).filter { i in
            isEligible(rows, at: i, overrides: overrides, floor: floor)
                && effectiveLabels(rows, at: i, overrides: overrides).contains(.luteal)
        }
        guard nights.count >= EngineParameters.Baseline.lutealMinimumValidNights else { return nil }
        return nights
    }

    /// `indices`（已按可用性筛过的升序下标）内该通道的非 nil 值，保持下标顺序。
    private static func values(_ channel: AcuteChannel, rows: [FeatureRow], indices: [Int]) -> [Double] {
        indices.compactMap { channel.value(in: rows[$0]) }
    }

    /// `indices` 内该通道的有效值（先按可用性筛），保持下标顺序。皮温趋势窗用。
    private static func eligibleValues(
        _ channel: AcuteChannel,
        rows: [FeatureRow],
        indices: ClosedRange<Int>,
        overrides: [Int: ContextLabel],
        floor: Int
    ) -> [Double] {
        indices.compactMap { i in
            isEligible(rows, at: i, overrides: overrides, floor: floor) ? channel.value(in: rows[i]) : nil
        }
    }

    // MARK: - 内部：单通道 median/MAD

    /// 单通道的窗口 median 与 MAD。`window` 是已按可用性筛过的升序下标（标准窗或黄体期分层窗）。
    /// 皮温走独立的去趋势分支（`skinTempBaseline`）。
    private static func channelBaseline(
        _ channel: AcuteChannel,
        rows: [FeatureRow],
        window: [Int],
        at t: Int,
        overrides: [Int: ContextLabel],
        floor: Int,
        offsets: PhaseOffsets? = nil
    ) -> (median: Double, mad: Double)? {
        if channel == .skinTemp {
            return skinTempBaseline(rows: rows, window: window, at: t, overrides: overrides, floor: floor, offsets: offsets)
        }
        let raw = offsets.map { offsets in
            window.compactMap { i in
                channel.value(in: rows[i]).map { value in
                    effectiveLabels(rows, at: i, overrides: overrides).contains(.luteal) ? value - offsets.offset(for: channel) : value
                }
            }
        } ?? values(channel, rows: rows, indices: window)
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
    ///
    /// 各夜的 `trend(i)` 与 `trend(t)` 由同一个 `SkinTempTrend` 按终点升序滑动求出（`window` 升序且都 < t），
    /// 与逐窗调 `rollingMedian(endingAt:)` 逐位相同（`SkinTempTrendTests` 钉住），但每个下标只判一次合格性、
    /// 不再为 16 个相邻窗各自筛选、分配、排序。
    ///
    /// 硬件更换下界 `floor` 同样作用于趋势窗（阶段 4 Task 4）：更换前的皮温不进任何一天的 60 日趋势。否则趋势要过约 30 夜才越过
    /// 阶跃，其间窗内各夜与当夜减去的趋势值不同步，负向的设备偏差会在更换后第 4–5 周凑出正的皮温 z（假的次要通道证据）。
    /// 代价：更换后第 13 夜起各夜的趋势才可算，皮温通道约 29 夜后恢复（其余三通道约 16 夜）。
    private static func skinTempBaseline(
        rows: [FeatureRow],
        window: [Int],
        at t: Int,
        overrides: [Int: ContextLabel],
        floor: Int,
        offsets: PhaseOffsets? = nil
    ) -> (median: Double, mad: Double)? {
        var trend = SkinTempTrend(rows: rows, overrides: overrides, floor: floor)

        // `window` 已按可用性筛过；趋势（60 日滚动中位数）不分层，见 `assess(… options:)` 的说明。
        var detrended: [Double] = []
        detrended.reserveCapacity(window.count)
        for i in window {
            guard let x = AcuteChannel.skinTemp.value(in: rows[i]),
                  let trendAtI = trend.median(endingAt: i)
            else { continue }
            // 相位偏移（阶段 7 Task 12）：黄体夜先扣偏移再去趋势；60 日趋势本身不扣（两个相位都在里面才是背景漂移）。
            if let offsets, effectiveLabels(rows, at: i, overrides: overrides).contains(.luteal) {
                detrended.append(x - offsets.skinTemp - trendAtI)
            } else {
                detrended.append(x - trendAtI)
            }
        }
        guard let trendAtT = trend.median(endingAt: t) else { return nil }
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
    ///
    /// 生产路径用 `SkinTempTrend` 的滑动实现；本函数是单窗参考实现，供上面那条窗长测试与「滑动 == 逐窗」等式测试。
    /// Public since 8 November 2026 (engines review E10): Insights' skin-temperature trend (`BandCalculator.skinTempTrend`) is
    /// this function, so the typical range and the chart subtract the engine's trend, not a copy of its rule.
    public static func rollingMedian(
        rows: [FeatureRow],
        endingAt end: Int,
        overrides: [Int: ContextLabel],
        floor: Int = 0
    ) -> Double? {
        let start = max(0, end - (EngineParameters.Baseline.skinTempDetrendWindowDays - 1))
        let values = eligibleValues(.skinTemp, rows: rows, indices: start...end, overrides: overrides, floor: floor)
        guard values.count >= EngineParameters.Baseline.skinTempTrendMinimumValidNights else { return nil }
        return DeterministicStats.median(values)
    }

    // MARK: - 内部：皮温 60 日趋势的滑动实现

    /// `rollingMedian(endingAt:)` 的滑动版：维护窗 `[max(0, end−59), end]` 内合格皮温值的升序数组，终点每前进一个下标
    /// 只做「移入 end（若合格）+ 移出 end−60（若合格）」两次二分与一次数组内移动。终点一次跳过 ≥ 60 个下标（或回退）时
    /// 整窗重建。中位数与 `DeterministicStats.median` 同式（奇数取中间、偶数取中间两数之和 / 2），而中位数只取决于
    /// 多重集，所以与逐窗「筛选 → 排序 → 取中位」逐位相同。相等值按下标先后排（插在相等值之后、删相等值里最早的），
    /// 与对按下标排列的值做稳定排序一致；比较相等而位不同的只有 ±0，皮温取不到。
    /// 窗内有 NaN 时逐窗结果本身未定义（`DeterministicStats` 的约定），滑动版在移出对不上时整窗重建：不越界，
    /// 且 NaN 移出窗后立刻回到与逐窗逐位相同（`SkinTempTrendTests.nonFiniteValuesDoNotTrap`）。
    struct SkinTempTrend {
        private let rows: [FeatureRow]
        private let overrides: [Int: ContextLabel]
        /// 硬件更换下界（阶段 4 Task 4）：下标 < floor 的夜不合格；0 = 不设。
        private let floor: Int
        /// 窗内合格皮温值，升序。
        private var sorted: [Double] = []
        /// 已纳入窗的最后一个下标；−1 表示还没有窗。
        private var end = -1

        init(rows: [FeatureRow], overrides: [Int: ContextLabel], floor: Int = 0) {
            self.rows = rows
            self.overrides = overrides
            self.floor = floor
            sorted.reserveCapacity(EngineParameters.Baseline.skinTempDetrendWindowDays)
        }

        /// 以 `newEnd` 为终点的 60 日趋势，等于 `RobustBaseline.rollingMedian(rows:endingAt: newEnd, overrides:, floor:)`。
        /// 按终点升序调用最省；任意顺序都对（跳跃或回退时重建）。
        mutating func median(endingAt newEnd: Int) -> Double? {
            let windowDays = EngineParameters.Baseline.skinTempDetrendWindowDays
            if newEnd < end || newEnd - end >= windowDays {
                rebuild(endingAt: newEnd)
            }
            while end < newEnd {
                end += 1
                if let value = eligibleSkinTemp(at: end) {
                    insert(value)
                }
                let leaving = end - windowDays
                if leaving >= 0, let value = eligibleSkinTemp(at: leaving), !remove(value) {
                    // 只有非有限值（NaN 让二分失准）会走到这里：整窗重建，多重集仍与逐窗相同，不越界。
                    rebuild(endingAt: newEnd)
                }
            }
            guard sorted.count >= EngineParameters.Baseline.skinTempTrendMinimumValidNights else { return nil }
            // 窗本身就是升序的：与 `DeterministicStats.median` 同式，不再拷贝排序。
            return DeterministicStats.medianOfSorted(sorted)
        }

        /// 第 i 行进趋势窗的皮温值：与 `eligibleValues(.skinTemp, …)` 同一判定（检测器可用、有效标签不含剔除标签、观测非 nil）。
        private func eligibleSkinTemp(at index: Int) -> Double? {
            RobustBaseline.isEligible(rows, at: index, overrides: overrides, floor: floor)
                ? AcuteChannel.skinTemp.value(in: rows[index])
                : nil
        }

        /// 插在所有 ≤ value 的元素之后。
        private mutating func insert(_ value: Double) {
            var low = 0
            var high = sorted.count
            while low < high {
                let middle = (low + high) / 2
                if sorted[middle] <= value {
                    low = middle + 1
                } else {
                    high = middle
                }
            }
            sorted.insert(value, at: low)
        }

        /// 删掉第一个不小于 value 的元素，返回是否删成。窗内值全有限时必然删成（它当初以同一判定插入，此后没有别的途径
        /// 删除，升序数组里第一个不小于它的就是与它相等的那个）。窗内有 NaN 时二分可能落到不等的元素、甚至落到末尾
        /// （`remove(at: count)` 越界），这时不删、返回 false，由调用方整窗重建——逐窗实现对 NaN 不崩（排序结果未定义但不越界），
        /// 滑动版不能比它更脆。
        private mutating func remove(_ value: Double) -> Bool {
            var low = 0
            var high = sorted.count
            while low < high {
                let middle = (low + high) / 2
                if sorted[middle] < value {
                    low = middle + 1
                } else {
                    high = middle
                }
            }
            guard low < sorted.count, sorted[low] == value else { return false }
            sorted.remove(at: low)
            return true
        }

        /// 整窗重建：清空后按下标升序把 `[max(0, newEnd−59), newEnd]` 的合格值逐个插入，`end` 置为 `newEnd`。
        private mutating func rebuild(endingAt newEnd: Int) {
            let windowDays = EngineParameters.Baseline.skinTempDetrendWindowDays
            sorted.removeAll(keepingCapacity: true)
            for index in max(0, newEnd - (windowDays - 1))...newEnd {
                if let value = eligibleSkinTemp(at: index) {
                    insert(value)
                }
            }
            end = newEnd
        }
    }
}
