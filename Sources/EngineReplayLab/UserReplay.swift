import Foundation
import Ingestion
import ModelEngine
import VitalsCore

/// 一个用户的一种回放：原始记录 → 生产建行（`FeatureRowBuilder`）与打标签（`ContextLabelSequencer`，含 LUTEAL）
/// → 引擎逐日推进（`EngineRunner.advance`，与全量 `replay` 逐位相同），记下每天的 `DayTrace`。
///
/// 逐日推进而不是一次 `replay`：确认层当天的 h 与「CUSUM 步之前是否清零」只在快照里，逐日读快照前后才拿得到
///（越阈统计与反事实重算要用）。结果与 `replay` 相同，只慢在每天重建一次运行内缓存。
public enum UserReplay {

    /// 建行与打标签，与 `EngineService.run` 的前半段同一顺序：先建无标签行给序列器算统计量，再把标签贴上去。
    ///
    /// 用户设置（`ProfileSettings`）的两个建行输入**故意取默认**：假日表 `.weekdayOnly`（只判星期）、换设备时刻为空。
    /// 合成用户没有居住地也不换设备：`LifePlanner` 的周末按星期排（年末与暑假是生活计划里的作息 / 饮酒成分，不是哪国的公共假日表），
    /// 给它套某国假日表反而让「工作日」二值项与生成模型对不上；硬件更换的效应由 ModelEngine 的设备阶跃测试单独验证（R4-4-1），
    /// 不混进人群回放。要改这两项先重跑回放、对照 `docs/replay-results.md` 第 12 节。手机上的这两项由组合根从 App Group 设置注入
    ///（`HolidayRegion.calendar(settings:locale:)`、`ProfileSettings.whoopHardwareChanges`），`lr-inspect` 读拷下来的设置文件走同一条路。
    public static func rows(records: SyntheticRecords, anchor: MenstrualAnchor?) -> [FeatureRow] {
        let mainSleeps = MainSleepIndex(sleeps: records.sleeps)
        let unlabeled = FeatureRowBuilder.rows(
            cycles: records.cycles, mainSleeps: mainSleeps, recoveries: records.recoveries,
            appleDailies: records.appleDailies, labels: [:]
        )
        let labels = ContextLabelSequencer.labels(
            cycles: records.cycles, mainSleeps: mainSleeps, recoveries: records.recoveries, rows: unlabeled, anchor: anchor
        )
        return unlabeled.map { $0.adding(labels: labels[$0.cycleID] ?? []) }
    }

    /// 行 → 生活计划夜。真实周期查表；占位行取前一行的夜 + 1。
    public static func nights(rows: [FeatureRow], records: SyntheticRecords) -> [Int] {
        var result: [Int] = []
        result.reserveCapacity(rows.count)
        for row in rows {
            if let night = records.nightByCycle[row.cycleID] {
                result.append(night)
            } else {
                result.append((result.last ?? -1) + 1)
            }
        }
        return result
    }

    /// 每行的 Apple 窗覆盖了几个白天：生产口径真实周期恒为 1（窗只含起床那一天）；旧口径 = 到下一个记录到的夜为止的夜数；占位行 0。
    public static func daytimeSpans(
        rows: [FeatureRow], records: SyntheticRecords, data: ReplayScenario.DataVariant = .production
    ) -> [Int] {
        let recordedNights = records.nightByCycle.values.sorted()
        var next: [Int: Int] = [:]
        for (index, night) in recordedNights.enumerated() {
            next[night] = index + 1 < recordedNights.count ? recordedNights[index + 1] : night + 1
        }
        return rows.map { row in
            guard let night = records.nightByCycle[row.cycleID], let following = next[night] else { return 0 }
            return data == .legacyAppleWindows ? following - night : 1
        }
    }

    /// 跑一种回放。`memo` 在同一用户的几种回放之间共享：注入之前的历史逐位相同，那段时间的校准直接命中备忘。
    /// 数据口径取 `scenario.data`（`PhysiologyModel` / `RecordAssembler`）。
    /// `freezeCap`：确认层冻结上限的变体（R4-5-1）；nil = 生产引擎（不传上限，取引擎自己的默认）。变体只改 `EngineRunner` 的
    /// `levelFreezeCapDays`，建行、打标签、种子与校准预算全部相同，所以变体之间的差别只来自上限本身。
    /// `longTermTrend`：长期层专用趋势滤波器的设置（裁定 R-F3 的网格）；nil = 生产设置。它只动 ln rMSSD 的长期发现与 `hrvTrend`，
    /// 别的逐日输出与生产引擎逐位相同。
    public static func run(
        user: SyntheticUser,
        scenario: ReplayScenario,
        effects: [InjectedEffect],
        calibrationSimulations: Int,
        memo: inout CalibrationMemo,
        freezeCap: LevelFreezeCapVariant? = nil,
        longTermTrend: LongTermTrendSettings? = nil
    ) -> UserRunTrace {
        let observations = PhysiologyModel.observe(user: user, effects: effects, data: scenario.data)
        let records = RecordAssembler.assemble(user: user, observations: observations, data: scenario.data)
        let anchor = user.anchor
        let rows = rows(records: records, anchor: anchor)
        let nightOfRow = nights(rows: rows, records: records)
        let spans = daytimeSpans(rows: rows, records: records, data: scenario.data)
        let profile = user.profile
        let rhrOptions = BaselineOptions.forProfile(profile).restricted(to: [.sleepRHR])
        let seed = ReplaySeed.derive(population: user.traits.populationSeed, user: user.traits.userIndex, stream: .engine)
        var snapshot = EngineSnapshot.initial(
            profile: profile, seed: seed, calibrationSimulations: calibrationSimulations, anchor: anchor
        )
        let trendSettings = longTermTrend ?? .production
        let capDays: Int?
        if let freezeCap {
            capDays = freezeCap.capDays
        } else {
            capDays = EngineParameters.CUSUM.levelFreezeCapDays
        }
        let trendDimension = FeatureModelSpecs.longTermTrendSpec(
            for: .lnRMSSD, profile: profile, trendDiscount: trendSettings.trendDiscount
        ).stateDimension

        var days: [DayTrace] = []
        days.reserveCapacity(rows.count)
        for t in rows.indices {
            // 第 0 步的重置按主通道滤波器到 t−1 为止的连续缺失判（`EngineRunner` 第 0 步）；冷启动重置把 h 打回起点。
            let gateMissing = snapshot.filters[EngineParameters.Runner.gateFeatureKey]?.consecutiveMissing ?? 0
            let reset = ColdStartGate.resetKind(consecutiveMissingDays: gateMissing)
            let threshold = reset == .coldStart ? EngineParameters.CUSUM.iidInitialThreshold : snapshot.cusum.threshold
            let relabelsBefore = snapshot.relabels
            let calibrationDayBefore = snapshot.lastCalibrationDay
            let activePhi = reset == .coldStart ? nil : snapshot.calibration?.phi
            // 与引擎第 3 步同一输入（步前的改标、档案选项），只算 RHR 通道：拿中位数与 MAD 做分母下限的反事实。
            let rhrBaseline = RobustBaseline.assess(rows: rows, at: t, labelOverrides: relabelsBefore, options: rhrOptions)

            let output = EngineRunner.advance(
                &snapshot, rows: rows, at: t, memo: &memo, levelFreezeCapDays: capDays, longTermTrend: trendSettings
            )

            let immuneRevoked = snapshot.relabels.contains { entry in
                entry.value == .transientImmune && relabelsBefore[entry.key] != .transientImmune
            }
            let residual = output.labels.isDisjoint(with: EngineParameters.Runner.cusumExcludedLabels)
                ? output.baselineZ[.sleepRHR]
                : nil
            let calibrated = snapshot.lastCalibrationDay != calibrationDayBefore && snapshot.lastCalibrationDay == t
            days.append(DayTrace(
                row: t,
                night: nightOfRow[t],
                isScored: rows[t].isScored,
                daytimeSpan: spans[t],
                layers: output.activeLayers,
                labels: output.labels,
                acute: output.acute,
                isYellow: output.acuteIsYellow,
                cusumStatistic: output.cusumStatistic,
                cusumIsRed: output.cusumIsRed,
                cusumResidual: residual,
                rhr: rows[t].detectorRow.sleepRHR,
                rhrMedian: rhrBaseline?.median[.sleepRHR],
                rhrMAD: rhrBaseline?.mad[.sleepRHR],
                respiratoryZ: output.baselineZ[.respiratoryRate],
                skinTempZ: output.baselineZ[.skinTemp],
                threshold: threshold,
                hasContextLabel: !rows[t].labels.isDisjoint(with: EngineParameters.AcuteRules.contextLabels),
                resetBeforeStep: reset != .none || immuneRevoked,
                kiviniemiTrigger: output.kiviniemiTrigger,
                band: output.band,
                longTermFindings: output.longTermFindings,
                behaviorFindings: output.behaviorFindings,
                calibration: calibrated ? snapshot.calibration : nil,
                activePhi: activePhi,
                rhrLevel: output.features[.sleepRHR]?.level,
                spo2Level: output.features[.spo2]?.level,
                featuresWithoutOutput: Set(FeatureKey.allCases.filter { output.features[$0] == nil }),
                lnRMSSDDeviation: output.features[.lnRMSSD]?.deviationFromLevel,
                hrvTrend: output.activeLayers.longTerm
                    ? HRVTrendSample(snapshot: snapshot, rows: rows, at: t, todayLabels: output.labels, stateDimension: trendDimension)
                    : nil
            ))
        }
        return UserRunTrace(scenario: scenario, effects: effects, rows: rows, days: days, finalRelabels: snapshot.relabels)
    }
}
