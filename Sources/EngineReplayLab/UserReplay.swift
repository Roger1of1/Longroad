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
        RowLabeler(records: records).rows(anchor: anchor)
    }

    /// 建一次无标签行与主睡眠索引，按锚点贴标签（阶段 7 的逐日锚点每换一次锚点重贴一次，走同一个生产序列器）。
    /// 阶段 7 Task 15：`clockShift` 交给序列器打 CLOCK_SHIFT；`unwellNights`（生活计划夜）上的行加 FEELING_UNWELL——实验室的标签按夜给
    ///（`UnwellTagBehavior`），不经 `UserStateTag` 的日期换算（那一步由序列器的单元测试钉住）。ALTITUDE 不在这里（`AltitudeDetector`）。
    struct RowLabeler {
        let records: SyntheticRecords
        let mainSleeps: MainSleepIndex
        let unlabeled: [FeatureRow]
        let clockShift: Bool
        let unwellRows: Set<Int>

        /// `appleLoad`：只戴 Apple Watch 时白天负荷进不进 strain 槽（车道 I T33b）；缺省生产，WHOOP 口径没有 `aw-` 周期、不受影响。
        /// `readingShift` (RD-2's replay evaluation, `LevelShiftEvaluation`): an unlabelled step added to the readings of the rows
        /// from its night on, before labelling; nil = the rows as built (bitwise the existing runs).
        init(
            records: SyntheticRecords, clockShift: Bool = false, unwellNights: Set<Int> = [],
            appleLoad: AppleLoadUse = EngineParameters.Covariates.appleLoadProduction, readingShift: ReadingShift? = nil
        ) {
            self.records = records
            let mainSleeps = MainSleepIndex(sleeps: records.sleeps)
            let built = FeatureRowBuilder.rows(
                cycles: records.cycles, mainSleeps: mainSleeps, recoveries: records.recoveries,
                appleDailies: records.appleDailies, labels: [:], appleLoad: appleLoad
            )
            let unlabeled = readingShift.map { $0.applied(to: built, nights: UserReplay.nights(rows: built, records: records)) } ?? built
            self.mainSleeps = mainSleeps
            self.unlabeled = unlabeled
            self.clockShift = clockShift
            let nightOfRow = UserReplay.nights(rows: unlabeled, records: records)
            // 只给真实周期加（占位行没有观测也没有标签，与序列器一致）。
            unwellRows = unwellNights.isEmpty
                ? []
                : Set(unlabeled.indices.filter { unwellNights.contains(nightOfRow[$0]) && records.nightByCycle[unlabeled[$0].cycleID] != nil })
        }

        func rows(anchor: MenstrualAnchor?) -> [FeatureRow] {
            let labels = ContextLabelSequencer.labels(
                cycles: records.cycles, mainSleeps: mainSleeps, recoveries: records.recoveries, rows: unlabeled, anchor: anchor,
                clockShift: clockShift
            )
            return decorated(labels)
        }

        /// 锚定相位规则（阶段 7 Task 12）：LUTEAL 按周期模型打（`ContextLabelSequencer` 的 `cycle:`）。
        func rows(cycle: CycleModel?) -> [FeatureRow] {
            let labels = ContextLabelSequencer.labels(
                cycles: records.cycles, mainSleeps: mainSleeps, recoveries: records.recoveries, rows: unlabeled, cycle: cycle,
                clockShift: clockShift
            )
            return decorated(labels)
        }

        private func decorated(_ labels: [CycleID: Set<ContextLabel>]) -> [FeatureRow] {
            unlabeled.enumerated().map { index, row in
                var added = labels[row.cycleID] ?? []
                if unwellRows.contains(index) { added.insert(.feelingUnwell) }
                return row.adding(labels: added)
            }
        }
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
    /// `tuning`：急性层 A3 的变体（阶段 7 Task 10，`AcuteTuning`）；nil = 生产引擎（`.production`）。与冻结上限一样只改引擎的一个注入口，
    /// 建行、打标签、种子与校准预算全部相同——AE 表的每个格都是引擎按该变体整段重跑，不是离线重算。
    /// 锚点（阶段 7 Task 1）：`anchors` nil = 用户自己的 `anchorSchedule`（阶段 6 人群整段一个全知锚点，与改动前逐位相同；
    /// 阶段 7 人群逐日按已登记的起点）。锚点一变就用生产序列器按新锚点重贴全部行的标签、写进快照，再推进当天——与 `EngineService`
    /// 的增量路径同一语义（已处理过的天不重算）。`UserRunTrace.rows` 是最后一天的行。
    /// `menstrual`（阶段 7 Task 12）：月经处理；nil = 生产（`.production`）。锚定相位规则下每天按「运行日之前已登记、不设回看」的起点建周期模型
    ///（`AnchorSchedule.cycleModel`，生殖区间取 `reproductiveStatus`），模型一变就照 `EngineService` 的锚点续跑（R-P7-21）：最早受影响夜 d
    ///（`CycleModelResume.earliestAffectedDay`，与 `EngineService` 同一份）之前那天的快照换上新模型、按新标签的行把 d…t−1 重算一遍（重算的输出不进轨迹——实时推送已经发生了，
    /// 只有之后的状态用重算的），再推进当天。旧相位规则不续跑（2.12.0 的「写进快照、只推进新行」，现行对照）。
    /// `labels`（阶段 7 Task 15）：标签打不打，缺省 = 生产（2.17.0 起 T15₀：CLOCK_SHIFT 照夏令时的偏移打，FEELING_UNWELL 只打 `unwellTags`
    /// 给的夜——别的表不模拟用户标身体不适，缺省为空）；W2 表的「现行」一行显式传 `.legacy`。
    /// `readingShift` (RD-2, 2 November 2026): an unlabelled step in the readings the rows carry, from its night on (`ReadingShift`);
    /// nil, the default, leaves every existing run bitwise unchanged.
    public static func run(
        user: SyntheticUser,
        scenario: ReplayScenario,
        effects: [InjectedEffect],
        calibrationSimulations: Int,
        memo: inout CalibrationMemo,
        freezeCap: LevelFreezeCapVariant? = nil,
        longTermTrend: LongTermTrendSettings? = nil,
        anchors: AnchorSchedule? = nil,
        tuning: AcuteTuning? = nil,
        menstrual: MenstrualTuning? = nil,
        reproductiveStatus: ReproductiveStatusCoverage = .unavailable,
        labels labelSettings: LabelSettings = .production,
        unwellTags: [UnwellTag] = [],
        longTermInference: LongTermInferenceSettings = .production,
        readingShift: ReadingShift? = nil
    ) -> UserRunTrace {
        // A realism data variant (TS-6) reads the variant person everywhere below: records, daytime heart rate, the cardio
        // channels and the menstrual anchors (`SyntheticUser.realized`; the production person for every other data variant).
        let user = user.realized(for: scenario.data)
        let observations = PhysiologyModel.observe(user: user, effects: effects, data: scenario.data)
        // 阶段 7 人群：白天零步心率与心肺通道只写进 Apple 记录的非引擎字段（Apple 日间 RHR、心率桶、`SyntheticAppleDay`），引擎输入不变。
        let daytime = user.traits.population == .phase7
            ? DaytimeHeartModel.generate(user: user, effects: effects, data: scenario.data)
            : nil
        let cardio = daytime.map { CardioChannels.generate(user: user, observations: observations, effects: effects, daytime: $0) }
        // Apple 单持（车道 I Task 29）：夜间读数换成 Apple Watch 的，记录经生产的 `AppleNightAssembler` 合成；其余口径照旧。
        let appleAssembly = scenario.data.isAppleWatch
            ? AppleRecordAssembler.assemble(
                user: user, observations: observations, effects: effects, daytime: daytime,
                ablation: scenario.data.appleAblation ?? .baseline
            )
            : nil
        let records = appleAssembly?.records
            ?? RecordAssembler.assemble(user: user, observations: observations, data: scenario.data, daytime: daytime, cardio: cardio)
        // 车道 I T38：Apple 口径每行的 SDNN 读数（按周期号找生活计划夜；占位行没有）。引擎不读，只记进轨迹。
        func sdnnReading(cycleID: CycleID) -> AppleNightReading? {
            guard let assembly = appleAssembly, let night = records.nightByCycle[cycleID],
                  assembly.readings.indices.contains(night) else { return nil }
            return assembly.readings[night]
        }
        let schedule = anchors ?? user.anchorSchedule
        // 车道 I T33b：Apple 口径的白天负荷用法（显式的 L∅ / L0 / L1 口径各用各的，其余 Apple 口径跟生产）。
        let appleLoad = scenario.data.appleLoad ?? EngineParameters.Covariates.appleLoadProduction
        let labeler = RowLabeler(
            records: records, clockShift: labelSettings.clockShift,
            unwellNights: labelSettings.feelingUnwell ? Set(unwellTags.flatMap { Array($0.nights) }) : [],
            appleLoad: appleLoad, readingShift: readingShift
        )
        // 行与生活计划夜的对应、Apple 窗覆盖的白天只看周期号，与标签无关：按无标签行算一次。
        let nightOfRow = nights(rows: labeler.unlabeled, records: records)
        let spans = daytimeSpans(rows: labeler.unlabeled, records: records, data: scenario.data)
        func anchor(atRow t: Int) -> MenstrualAnchor? {
            schedule.anchor(night: nightOfRow.indices.contains(t) ? nightOfRow[t] : 0, nights: user.nights)
        }
        let menstrualTuning = menstrual ?? .production
        let acuteTuning = tuning ?? .production
        let anchored = menstrualTuning.phaseRule == .anchoredCycle
        func cycle(atRow t: Int) -> CycleModel? {
            schedule.cycleModel(
                night: nightOfRow.indices.contains(t) ? nightOfRow[t] : 0, nights: user.nights, reproductiveStatus: reproductiveStatus
            )
        }
        var currentAnchor = anchored ? nil : anchor(atRow: 0)
        var currentCycle = anchored ? cycle(atRow: 0) : nil
        // 序列器贴好的行（不含 ALTITUDE）；每天引擎看到的行 = 它 + 到当天为止已知的 ALTITUDE（阶段 7 Task 15）。
        var baseRows = anchored ? labeler.rows(cycle: currentCycle) : labeler.rows(anchor: currentAnchor)
        var anchorChanges = 0
        // 车道 I T33a（ModelEngine 2.14.0）：Apple 口径的引擎档案带 `nightSource: .appleWatch`（回归块两列、不用慢波 HRV 规则），与组合根一致。
        let profile = scenario.data.isAppleWatch
            ? user.profile.with(nightSource: .appleWatch).with(appleLoad: appleLoad)
            : user.profile
        let rhrOptions = BaselineOptions.forProfile(profile).restricted(to: [.sleepRHR])
        // 阶段 7 Task 15：ALTITUDE 按 `AltitudeDetector.events` 的「哪一行处理完才知道」逐日贴——起段的前 K − 1 夜是事后补标，
        // 补标那天照 `EngineService`（行摘要变了 → 从更早的检查点续跑）从最早受影响的夜重算，已经发生的实时输出不改。
        func altitudeEvents(_ base: [FeatureRow]) -> [(index: Int, knownAt: Int)] {
            guard let settings = labelSettings.altitude else { return [] }
            return AltitudeDetector.events(rows: base, profile: profile, settings: settings)
        }
        func withAltitude(_ base: [FeatureRow], _ events: [(index: Int, knownAt: Int)], through t: Int) -> [FeatureRow] {
            guard !events.isEmpty else { return base }
            var result = base
            for event in events where event.knownAt <= t {
                result[event.index] = result[event.index].adding(labels: [.altitude])
            }
            return result
        }
        var altitude = altitudeEvents(baseRows)
        var rows = baseRows
        let seed = ReplaySeed.derive(population: user.traits.populationSeed, user: user.traits.userIndex, stream: .engine)
        var snapshot = EngineSnapshot.initial(
            profile: profile, seed: seed, calibrationSimulations: calibrationSimulations, anchor: currentAnchor,
            cycleModel: currentCycle
        )
        /// 锚定规则的续跑用：最近 `resumeReach` 天每天推进后的快照（生产的检查点更稀，但从更早的检查点续跑结果逐位相同）。
        var recent: [Int: EngineSnapshot] = [:]
        let resumeReach = 60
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
            // 逐日锚点：变了就按新锚点重贴标签、写进快照（`EngineService` 增量路径的 `snapshot.anchor = anchor`）。
            if !schedule.isFixed, !anchored {
                let today = anchor(atRow: t)
                if today != currentAnchor {
                    currentAnchor = today
                    baseRows = labeler.rows(anchor: today)
                    altitude = altitudeEvents(baseRows)
                    rows = withAltitude(baseRows, altitude, through: t - 1)
                    snapshot.anchor = today
                    anchorChanges += 1
                }
            }
            // 锚定规则（阶段 7 Task 12）：模型变了就按 `EngineService` 的锚点续跑。
            if !schedule.isFixed, anchored {
                let today = cycle(atRow: t)
                if today != currentCycle {
                    let relabeledBase = labeler.rows(cycle: today)
                    let relabeledAltitude = altitudeEvents(relabeledBase)
                    let relabeled = withAltitude(relabeledBase, relabeledAltitude, through: t - 1)
                    if let affected = CycleModelResume.earliestAffectedDay(old: currentCycle, new: today, rows: relabeled, through: t - 1) {
                        var restored: EngineSnapshot
                        if affected == 0 {
                            restored = EngineSnapshot.initial(
                                profile: profile, seed: seed, calibrationSimulations: calibrationSimulations, cycleModel: today
                            )
                        } else if var kept = recent[affected - 1] {
                            kept.cycleModel = today
                            restored = kept
                        } else {
                            restored = EngineRunner.replay(
                                rows: Array(relabeled[..<affected]), profile: profile, seed: seed,
                                calibrationSimulations: calibrationSimulations, cycle: today, memo: &memo,
                                levelFreezeCapDays: capDays, longTermTrend: trendSettings, tuning: acuteTuning, menstrual: menstrualTuning,
                                longTermInference: longTermInference
                            ).snapshot
                        }
                        for k in affected..<t {
                            _ = EngineRunner.advance(
                                &restored, rows: relabeled, at: k, memo: &memo, levelFreezeCapDays: capDays,
                                longTermTrend: trendSettings, tuning: acuteTuning, menstrual: menstrualTuning,
                                longTermInference: longTermInference
                            )
                            recent[k] = restored
                        }
                        snapshot = restored
                    } else {
                        snapshot.cycleModel = today
                    }
                    rows = relabeled
                    baseRows = relabeledBase
                    altitude = relabeledAltitude
                    currentCycle = today
                    anchorChanges += 1
                }
            }
            // 阶段 7 Task 15：今天才知道的 ALTITUDE（起段时补标前几夜）→ 从最早受影响的夜续跑；然后贴上到今天为止已知的。
            if labelSettings.altitude != nil {
                let known = withAltitude(baseRows, altitude, through: t)
                if let earliest = altitude.filter({ $0.knownAt == t && $0.index < t }).map(\.index).min() {
                    var restored: EngineSnapshot
                    if earliest > 0, let kept = recent[earliest - 1] {
                        restored = kept
                    } else if earliest == 0 {
                        restored = EngineSnapshot.initial(
                            profile: profile, seed: seed, calibrationSimulations: calibrationSimulations, anchor: currentAnchor,
                            cycleModel: currentCycle
                        )
                    } else {
                        restored = EngineRunner.replay(
                            rows: Array(known[..<earliest]), profile: profile, seed: seed, calibrationSimulations: calibrationSimulations,
                            anchor: currentAnchor, cycle: currentCycle, memo: &memo, levelFreezeCapDays: capDays,
                            longTermTrend: trendSettings, tuning: acuteTuning, menstrual: menstrualTuning,
                            longTermInference: longTermInference
                        ).snapshot
                    }
                    for k in earliest..<t {
                        _ = EngineRunner.advance(
                            &restored, rows: known, at: k, memo: &memo, levelFreezeCapDays: capDays,
                            longTermTrend: trendSettings, tuning: acuteTuning, menstrual: menstrualTuning,
                            longTermInference: longTermInference
                        )
                        recent[k] = restored
                    }
                    if !anchored { restored.anchor = currentAnchor }
                    snapshot = restored
                }
                rows = known
            }
            // 第 0 步的重置按主通道滤波器到 t−1 为止的连续缺失判（`EngineRunner` 第 0 步）；冷启动重置把 h 打回起点。
            let gateMissing = snapshot.filters[EngineParameters.Runner.gateFeatureKey]?.consecutiveMissing ?? 0
            let reset = ColdStartGate.resetKind(consecutiveMissingDays: gateMissing)
            let threshold = reset == .coldStart ? EngineParameters.CUSUM.iidInitialThreshold : snapshot.cusum.threshold
            let relabelsBefore = snapshot.relabels
            let calibrationDayBefore = snapshot.lastCalibrationDay
            let activePhi = reset == .coldStart ? nil : snapshot.calibration?.phi
            // 与引擎第 3 步同一输入（步前的改标、档案选项），只算 RHR 通道：拿中位数与 MAD 做分母下限的反事实。
            let rhrBaseline = RobustBaseline.assess(rows: rows, at: t, labelOverrides: relabelsBefore, options: rhrOptions)
            // 协变量的状态（阶段 7 Task 14 的 AF 表）：列与锚点无关，与引擎第 2 步同一输入。
            let covariates = CovariateBuilder.regressors(rows: rows, at: t, profile: profile)
            // 第 0 步把 SWC 状态换成初值的两种情形（`EngineSnapshot.resetColdStart` / `applyHardwareChange`）：持续带随之清零。
            let swcReset = reset == .coldStart || rows[t].hardwareChanged

            let output = EngineRunner.advance(
                &snapshot, rows: rows, at: t, memo: &memo, levelFreezeCapDays: capDays, longTermTrend: trendSettings,
                tuning: acuteTuning, menstrual: menstrualTuning,
                longTermInference: longTermInference
            )
            if anchored || labelSettings.altitude != nil {
                recent[t] = snapshot
                recent.removeValue(forKey: t - resumeReach)
            }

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
                hasContextLabel: !rows[t].labels.isDisjoint(with: menstrualTuning.handling.r0Labels),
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
                    : nil,
                rhrZ: output.baselineZ[.sleepRHR],
                lnRMSSDZ: output.baselineZ[.lnRMSSD],
                // Apple 档案（T33a）的两列是 WHOOP 的第 1、2 列：下标按 WHOOP 的三列口径记，strain 列在 Apple 上是结构性没有、不算缺。
                missingCovariateColumns: covariates.isEstablished
                    ? covariates.missingColumns.map { profile.nightSource == .appleWatch ? $0 + 1 : $0 }
                    : nil,
                lnRMSSDUpdated: output.features[.lnRMSSD]?.standardizedInnovation != nil,
                rhrUpdated: output.features[.sleepRHR]?.standardizedInnovation != nil,
                sustainedBand: output.sustainedBand ?? output.band,
                swcCenter: output.activeLayers.swcBand ? snapshot.swc.baselineMean : nil,
                swcHalfWidth: output.activeLayers.swcBand ? snapshot.swc.bandHalfWidth : nil,
                swcRolling7Mean: output.swcRolling7Mean,
                swcStateReset: swcReset,
                rhrDeviation: output.features[.sleepRHR]?.deviationFromLevel,
                relabelsChanged: snapshot.relabels == relabelsBefore ? nil : snapshot.relabels,
                lnSDNN: sdnnReading(cycleID: rows[t].cycleID).flatMap { $0.sdnn > 0 && $0.sdnn.isFinite ? log($0.sdnn) : nil },
                sdnnSampleCount: sdnnReading(cycleID: rows[t].cycleID)?.sdnnSampleCount,
                cusumGateWithheld: output.cusumGateWithheld,
                daytimeHeartZ: output.baselineAuxiliaryZ?[.daytimeRestingHeartRate],
                resetKind: reset,
                totalSleepInnovation: output.features[.totalSleepTime]?.standardizedInnovation,
                sleepOnsetInnovation: output.features[.sleepOnsetShift]?.standardizedInnovation,
                stepsInnovation: output.features[.steps]?.standardizedInnovation
            ))
        }
        return UserRunTrace(
            scenario: scenario, effects: effects, rows: rows, days: days, finalRelabels: snapshot.relabels, anchorChanges: anchorChanges,
            appleDailies: records.appleDailies
        )
    }
}
