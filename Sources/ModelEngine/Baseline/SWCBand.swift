import Foundation
import VitalsCore

/// 规格 5.5 的 HRV 决策带:保留运动科学的 SWC 验证方法,不依赖 DLM。
///
/// 每天一步,顺序固定:① 建立/重算带 → ② 7 日均值与位置(用①刚算出的带) → ④ 持续带位置(用②的同一组量,阶段 7 Task 16)
/// → ③ Kiviniemi 日级触发。
/// 纯函数:同一 `(state, rows, t, labelOverrides)` 两次调用得到逐位相同的状态与输出。
/// 所有窗口按 `rows` 下标取(引擎的「第 t 天」),不看日历。
///
/// 硬件更换下界(阶段 4 Task 4,规格 5.7):t 往回 `hardwareChangeLookbackDays` 内有 `hardwareChanged` 的行时,取最晚的一行 c
///(`HardwareChangeFloor`),下标 < c 的夜对建立窗、重算窗、7 日均值、Kiviniemi 一律不可用。`EngineRunner` 在 c 那天把状态换成
/// `SWCState()`,带因此要等 c 之后凑满 14 个合格夜才重新建立——否则建立窗当天就会用更换前的 28 夜把带建回去,重置等于没做。
public enum SWCBand {

    /// 第 t 天推进一步。t 越界时不改状态,返回 `.unavailable` / nil / false。
    ///
    /// 第 i 行的有效标签 = `rows[i].labels ∪ {labelOverrides[i]}`:急性层事后改标(R1 次夜确认、R3 撤销簇)累积在
    /// `EngineSnapshot.relabels`,当夜 R1 判定的临时 EXOGENOUS 也走同一入口,由 `EngineRunner` 传入(R-8-4)。
    /// 规格 5.5「带 EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE 标签的夜不参与带的判定」因此对当夜与已改标的历史夜同时成立。
    ///
    /// ④ 持续带位置（阶段 7 Task 16，ModelEngine 2.13.0，裁定 R-P7-26）：当天有逐日位置（带已建立、7 日均值可算）时，以同一个中心、
    /// 半宽与 7 日均值推进 `state.sustained`（`SustainedBandState.advance`）；否则不推进也不清零，持续位置记 `.unavailable`。
    /// `sustainedSettings` 只给测试与回放实验室的离线对照；引擎传生产值。`minimumHalfWidth`（带的半宽下限）同样只给实验室的离线变体
    ///（车道 I T38：只有 SDNN 的表另设下限）；引擎传生产值 `EngineParameters.SWC.minimumHalfWidth`。
    public static func step(
        _ state: inout SWCState,
        rows: [FeatureRow],
        at t: Int,
        labelOverrides: [Int: ContextLabel] = [:],
        sustainedSettings: SustainedBandSettings = .production,
        minimumHalfWidth: Double = EngineParameters.SWC.minimumHalfWidth
    ) -> SWCStep {
        guard rows.indices.contains(t) else {
            return SWCStep(position: .unavailable, sustainedPosition: .unavailable, rolling7Mean: nil, kiviniemiDailyTrigger: false)
        }
        let floor = HardwareChangeFloor.index(rows: rows, at: t, lookback: hardwareChangeLookbackDays)
        maintainBand(&state, rows: rows, at: t, overrides: labelOverrides, floor: floor, minimumHalfWidth: minimumHalfWidth)
        let rolling = rolling7Mean(rows: rows, at: t, overrides: labelOverrides, floor: floor)
        let position = bandPosition(state: state, rolling7Mean: rolling)
        let sustained = sustainedPosition(&state, position: position, rolling7Mean: rolling, settings: sustainedSettings)
        let trigger = kiviniemiTrigger(rows: rows, at: t, overrides: labelOverrides, floor: floor)
        return SWCStep(position: position, sustainedPosition: sustained, rolling7Mean: rolling, kiviniemiDailyTrigger: trigger)
    }

    /// 一步从 t 往回会读到的最远距离:建立窗与重算窗都是 `rows[t−28..<t]`(R-F1;Kiviniemi 10、7 日均值、连降 2 天都在其内)。
    /// 硬件更换下界只在这段里找——更早的更换行比任何会被读到的夜都早。
    static let hardwareChangeLookbackDays = EngineParameters.SWC.recomputeWindowCycles

    // MARK: - ① 建立与重算

    /// 未建立:t ≥ 28 时用 `rows[t−28..<t]` 建立(t = 28 即 `rows[0..<28]`);有效夜不足则次日用滚动窗重试。
    /// 已建立(R-F1,实地核对 1,取代 R-1-4 的「每 28 天以 60 日窗」):**每天**用 `rows[t−28..<t]` 重算均值与带宽(不含当夜);
    /// 有效夜不足 14 则保留旧带、不更新 `lastRecomputeDay`,次日重试(R-11-1)。
    private static func maintainBand(
        _ state: inout SWCState, rows: [FeatureRow], at t: Int, overrides: [Int: ContextLabel], floor: Int, minimumHalfWidth: Double
    ) {
        let isEstablished = state.bandHalfWidth != nil && state.baselineMean != nil
        let window: Range<Int>
        if isEstablished {
            // 规格 5.5「此后 60 日滚动或每 4 周重算」→ R-F1:每天滚动,窗取最近 28 行(一眼坡度量的是「今天相对最近 4 周的常态」,
            // 更长的趋势归长期层与行为层)。
            window = max(0, t - EngineParameters.SWC.recomputeWindowCycles)..<t
        } else {
            // 规格 5.5「SD 取 4 周基线期每日值(前 28 天)」;R-11-1:建立窗滚动 rows[t−28..<t]。
            guard t >= EngineParameters.SWC.establishmentWindowCycles else { return }
            window = (t - EngineParameters.SWC.establishmentWindowCycles)..<t
        }
        guard let band = computeBand(
            rows: rows, in: window, overrides: overrides, floor: floor, minimumHalfWidth: minimumHalfWidth
        ) else { return }
        state.bandHalfWidth = band.halfWidth
        state.baselineMean = band.mean
        state.lastRecomputeDay = t
    }

    /// 窗内有效 ln rMSSD 的均值与 SWC = max(0.5 × 样本 SD, 0.06)。有效夜 < 14 返回 nil。
    private static func computeBand(
        rows: [FeatureRow], in window: Range<Int>, overrides: [Int: ContextLabel], floor: Int, minimumHalfWidth: Double
    ) -> (halfWidth: Double, mean: Double)? {
        let values = eligibleValues(rows: rows, in: window, overrides: overrides, floor: floor)
        guard values.count >= EngineParameters.SWC.baselineMinimumValidNights,
              let mean = DeterministicStats.mean(values),
              let sd = DeterministicStats.sampleSD(values) else { return nil }
        // 规格 5.5:SWC = 0.5 × SD,下限 0.06(带宽不应窄于设备误差)。
        let lowerBound = halfWidthLowerBound(
            rows: rows, in: window, overrides: overrides, floor: floor, minimumHalfWidth: minimumHalfWidth
        )
        let halfWidth = max(EngineParameters.SWC.sdMultiplier * sd, lowerBound)
        return (halfWidth: halfWidth, mean: mean)
    }

    /// 半宽下限:车道 I T38 第二部分,窗里的有效夜读的是只有 SDNN 的表的 ln SDNN 时,下限提到 `sdnnMinimumHalfWidth`
    ///(0.20,第 29 节 AN 表选中);否则 `minimumHalfWidth`。`computeBand` 与 RD-1 的窗口重建(`uncertaintyWindows`)共用。
    static func halfWidthLowerBound(
        rows: [FeatureRow], in window: Range<Int>, overrides: [Int: ContextLabel], floor: Int, minimumHalfWidth: Double
    ) -> Double {
        let usesSDNN = window.contains { rows[$0].swcHRVIsSDNN && eligibleValue(rows, at: $0, overrides: overrides, floor: floor) != nil }
        return usesSDNN ? max(minimumHalfWidth, EngineParameters.SWC.sdnnMinimumHalfWidth) : minimumHalfWidth
    }

    // MARK: - ② 比较量与位置

    /// `rows[max(0, t−6)...t]` 的有效 ln rMSSD 均值(含当夜)。
    /// 有效夜 < 5(t < 56)或 < 3(t ≥ 56)返回 nil。规格 5.5:「7 日窗内有效夜 ≥3 才评估(前 8 周 ≥5)」。
    private static func rolling7Mean(
        rows: [FeatureRow], at t: Int, overrides: [Int: ContextLabel], floor: Int
    ) -> Double? {
        let values = eligibleValues(rows: rows, in: rollingWindow(at: t), overrides: overrides, floor: floor)
        guard values.count >= rollingMinimumValidNights(at: t) else { return nil }
        return DeterministicStats.mean(values)
    }

    /// 7 日窗 `rows[max(0, t−6)...t]`(含当夜)。`rolling7Mean` 与 RD-1 的窗口重建共用。
    static func rollingWindow(at t: Int) -> Range<Int> {
        max(0, t - (EngineParameters.SWC.rollingWindowCycles - 1))..<(t + 1)
    }

    /// 7 日窗的最少有效夜:t < 56 为 5,之后为 3(规格 5.5)。
    static func rollingMinimumValidNights(at t: Int) -> Int {
        t < EngineParameters.SWC.earlyPhaseCycles
            ? EngineParameters.SWC.earlyRollingMinimumValidNights
            : EngineParameters.SWC.rollingMinimumValidNights
    }

    /// 带未建立或 7 日均值缺失 → `.unavailable`;严格高于上沿 → `.above`;严格低于下沿 → `.below`;否则 `.within`。
    private static func bandPosition(state: SWCState, rolling7Mean: Double?) -> BandPosition {
        guard let halfWidth = state.bandHalfWidth,
              let center = state.baselineMean,
              let rolling = rolling7Mean else { return .unavailable }
        if rolling > center + halfWidth { return .above }
        if rolling < center - halfWidth { return .below }
        return .within
    }

    // MARK: - ④ 持续带位置（坡度档滞回，阶段 7 Task 16）

    /// 可评估日（逐日位置不是 `.unavailable`）以当天的中心、半宽与 7 日均值推进持续带；不可评估日不动状态、返回 `.unavailable`。
    /// 「可评估」与 `bandPosition` 的三个前提逐条相同（带已建立、7 日均值非 nil）。
    private static func sustainedPosition(
        _ state: inout SWCState, position: BandPosition, rolling7Mean: Double?, settings: SustainedBandSettings
    ) -> BandPosition {
        guard position != .unavailable,
              let halfWidth = state.bandHalfWidth,
              let center = state.baselineMean,
              let rolling = rolling7Mean else { return .unavailable }
        return state.sustained.advance(rolling7Mean: rolling, center: center, halfWidth: halfWidth, settings: settings)
    }

    // MARK: - ③ Kiviniemi 日级触发

    /// 规格 5.5:「单夜 ln rMSSD < 10 日均值 − 1 SD,或连续 2 天下降」。当夜无效时一律 false。
    ///
    /// 均值分支:H = `rows[max(0, t−10)..<t]` 的有效值(10 行、不含当夜),|H| ≥ 5,x_t < mean(H) − 1 × sampleSD(H)。
    /// 下降分支:`rows[t]`、`rows[t−1]`、`rows[t−2]` 三夜都有效且 x_t < x_{t−1} < x_{t−2};任一夜无效或持平即 false,
    /// 按下标严格判定,不跳过无效夜去找「最近的有效夜」。
    /// 两个分支各自判定,一个分支的有效夜不足不影响另一个(R-11-1)。
    private static func kiviniemiTrigger(
        rows: [FeatureRow], at t: Int, overrides: [Int: ContextLabel], floor: Int
    ) -> Bool {
        // 车道 I T38 第二部分:Kiviniemi 只看 ln rMSSD(只有 SDNN 的表的夜不触发,计划「只进坡度」)。
        guard let today = eligibleValue(rows, at: t, overrides: overrides, floor: floor, sdnn: false) else { return false }

        var belowMeanMinusSD = false
        let historyStart = max(0, t - EngineParameters.SWC.kiviniemiWindowCycles)
        let history = eligibleValues(rows: rows, in: historyStart..<t, overrides: overrides, floor: floor, sdnn: false)
        if history.count >= EngineParameters.SWC.kiviniemiMinimumValidNights,
           let mean = DeterministicStats.mean(history),
           let sd = DeterministicStats.sampleSD(history) {
            belowMeanMinusSD = today < mean - EngineParameters.SWC.kiviniemiSDMultiplier * sd
        }

        var consecutiveDecline = t >= EngineParameters.SWC.kiviniemiDeclineDays
        if consecutiveDecline {
            var later = today
            for back in 1...EngineParameters.SWC.kiviniemiDeclineDays {
                guard let earlier = eligibleValue(rows, at: t - back, overrides: overrides, floor: floor, sdnn: false), later < earlier else {
                    consecutiveDecline = false
                    break
                }
                later = earlier
            }
        }

        return belowMeanMinusSD || consecutiveDecline
    }

    // MARK: - 有效夜

    /// 第 i 行有效夜的 ln rMSSD:检测器可用(已打分且非 `user_calibrating`,规格 5.7;阶段 3 Task 2 之前只看 isScored)、
    /// 有效标签(自带 ∪ 覆盖)与 `EngineParameters.SWC.excludedLabels` 无交集、观测非 nil;否则 nil。规格 5.5 末条。
    /// TRAINING / LATE / WEEKEND / LUTEAL / CLOCK_SHIFT 不在排除之列。建立窗、每日重算窗、7 日均值、Kiviniemi 都走这里,
    /// 校准夜因此一律不进带的判定。下标 < 硬件更换下界 `floor`(阶段 4 Task 4;0 = 不设)的夜同样不可用。
    /// `sdnn`:没有 ln rMSSD 时退不退到 ln SDNN(带与 7 日均值退,Kiviniemi 不退;车道 I T38 第二部分)。
    static func eligibleValue(
        _ rows: [FeatureRow], at i: Int, overrides: [Int: ContextLabel], floor: Int, sdnn: Bool = true
    ) -> Double? {
        let row = rows[i]
        guard i >= floor, row.isDetectorEligible else { return nil }
        var labels = row.labels
        if let override = overrides[i] {
            labels.insert(override)
        }
        guard labels.isDisjoint(with: EngineParameters.SWC.excludedLabels) else { return nil }
        // 车道 I T38 第二部分:ln rMSSD,没有时退到只有 SDNN 的表的 ln SDNN(WHOOP 行没有它,与 2.15.0 逐位相同)。
        return sdnn ? row.swcHRV : row.lnRMSSD
    }

    /// 一段下标里的有效 ln rMSSD,保持行顺序(求和顺序固定,保证逐位可复现)。
    static func eligibleValues(
        rows: [FeatureRow], in window: Range<Int>, overrides: [Int: ContextLabel], floor: Int, sdnn: Bool = true
    ) -> [Double] {
        window.compactMap { eligibleValue(rows, at: $0, overrides: overrides, floor: floor, sdnn: sdnn) }
    }
}
