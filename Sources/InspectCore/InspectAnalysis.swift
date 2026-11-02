import Foundation
import Ingestion
import ModelEngine
import VitalsCore

/// 报告各节共用的中间结果：档案、建好的行、全量重放的逐日输出。只算一次。
///
/// 建行与 `EngineService.run` 同一条路：`MainSleepIndex` 配主睡眠 → 无标签的行 → `ContextLabelSequencer` 打标签 → 贴上标签。
/// 假日表与换设备时刻也与手机的组合根同源（`AppEnvironment` 构造 `EngineService` 的那两个闭包）：
/// `HolidayRegion.calendar(settings:locale:)` 与 `ProfileSettings.whoopHardwareChanges`，`settings` 取拷下来的 App Group 设置
///（`InspectSettings`），`locale` 只带手机的设备地区（`InspectOptions.deviceRegion`）。
/// 重放 = `EngineRunner.replay`（库里**全部**行、生产校准预算），不是 `EngineService`：这里不写库、不读检查点、不看快照新旧。
struct InspectAnalysis: Sendable {
    let dataset: InspectDataset
    let options: InspectOptions
    /// 建行用的用户设置（`dataset.settings.profile`；没有设置文件时是默认值）。
    let settings: ProfileSettings
    /// 解析出的假日区域（`HolidayRegion.resolve`：设置页的选择 > 设备地区 > WORLD）。
    let holidayRegion: String
    /// 建行用的假日表（WORLD → `.weekdayOnly`）。
    let holidays: HolidayCalendar
    let mainSleeps: MainSleepIndex
    /// Apple 夜合成出的换表时刻（车道 I，R-P7-I16；`AppleNightAssembler.deviceChanges`），升序；WHOOP 用户为空。
    let appleWatchChanges: [Date]
    /// 建行用的硬件更换 = 设置里登记的 WHOOP 更换 ∪ `appleWatchChanges`，换过夜间来源时按来源归段并加上换的时刻（`NightSourceTimeline.hardwareChanges`），
    /// 升序——与 `EngineService` 读的 `HardwareChanges.all` 同一口径。
    let hardwareChanges: [Date]
    /// 从库里第 0 个周期起、下标连续（缺失周期是占位行）的引擎输入行，带标签。
    let rows: [FeatureRow]
    /// 解出来的档案；缺性别或年龄时 nil（重放与年龄两节跳过）。
    let profile: UserProfile?
    /// 档案从哪来（快照 / 命令行 / 缺）。
    let profileNote: String
    let seed: UInt64
    let seedNote: String
    /// 月经锚点：取快照里上次运行用的那份（生产每次从 HealthKit 读，Mac 上读不到）。旧相位规则下用它。
    let anchor: MenstrualAnchor?
    /// 月经周期模型（阶段 7 Task 12）：快照里上次运行用的那份（`cycleModel`，旧快照按旧锚点的输入建）；锚定相位规则下用它。
    let cycleModel: CycleModel?
    /// 全量重放的逐日输出，下标 = 行下标；没有档案或没有行时 nil。
    let outputs: [DailyEngineOutput]?
    /// 全量重放结束时的快照（第 9 节按它的改标与急性激活记录重算刻度诊断）；与 `outputs` 同时为 nil。
    let finalSnapshot: EngineSnapshot?
    /// The full replay's calibration memo (`CalibrationMemo`): section 14's counterfactual replays start from it, so a calibration
    /// whose φ is bit for bit production's is taken from it, with the same result (empty without a replay).
    let calibrationMemo: CalibrationMemo
    /// 第 0 项的逐周期核对（报告头与第 2 节共用）。
    let cycleAudit: CycleModelAudit.Result

    init(dataset: InspectDataset, options: InspectOptions) {
        self.dataset = dataset
        self.options = options
        let snapshot = dataset.storedSnapshot?.snapshot
        let settings = dataset.settings.profile
        self.settings = settings
        let locale = options.deviceRegion?.locale ?? Locale(identifier: "und")
        holidayRegion = HolidayRegion.resolve(settings: settings, locale: locale)
        let holidays = HolidayRegion.calendar(settings: settings, locale: locale)
        self.holidays = holidays

        let mainSleeps = MainSleepIndex(sleeps: dataset.sleeps)
        self.mainSleeps = mainSleeps
        let appleWatchChanges = AppleNightAssembler.assemble(dataset.appleNights).deviceChanges.sorted()
        self.appleWatchChanges = appleWatchChanges
        let hardwareChanges = dataset.nightSourceTimeline.hardwareChanges(whoop: settings.whoopHardwareChanges, appleWatch: appleWatchChanges)
        self.hardwareChanges = hardwareChanges
        let anchor = snapshot?.anchor
        self.anchor = anchor
        let cycleModel = snapshot.flatMap { $0.cycleModel ?? $0.anchor.map(CycleModel.init(legacy:)) }
        self.cycleModel = cycleModel
        // 与 `EngineService` 同一条路：生产的相位规则决定 LUTEAL 按哪一份打、引擎读哪一份。
        let anchored = MenstrualTuning.production.phaseRule == .anchoredCycle
        let unlabeled = FeatureRowBuilder.rows(
            cycles: dataset.cycles, mainSleeps: mainSleeps, recoveries: dataset.recoveries,
            appleDailies: Self.dailiesByCycle(dataset.appleDailies), labels: [:],
            holidays: holidays, hardwareChanges: hardwareChanges
        )
        // 阶段 7 Task 15：CLOCK_SHIFT 与 FEELING_UNWELL 按生产的 `LabelSettings` 打（进行中的标签不设「今天」：库里的行都不晚于引擎上次运行，结果相同）。
        let labelSettings = LabelSettings.production
        let labels = ContextLabelSequencer.labels(
            cycles: dataset.cycles, mainSleeps: mainSleeps, recoveries: dataset.recoveries, rows: unlabeled,
            anchor: anchored ? nil : anchor, cycle: anchored ? cycleModel : nil, holidays: holidays,
            clockShift: labelSettings.clockShift, unwellTags: labelSettings.feelingUnwell ? dataset.userStateTags : []
        )
        let rows = unlabeled.map { $0.adding(labels: labels[$0.cycleID] ?? []) }
        self.rows = rows
        cycleAudit = CycleModelAudit.audit(
            cycles: dataset.cycles, sleeps: dataset.sleeps, recoveries: dataset.recoveries,
            appleDailies: Self.dailiesByCycle(dataset.appleDailies)
        )

        let resolved = Self.resolveProfile(
            options: options, snapshotProfile: snapshot?.profile,
            latestCycleIsAppleNight: dataset.cycles.last.map { AppleNightRecord.isAppleNight($0.cycleID) } ?? false
        )
        profile = resolved.profile
        profileNote = resolved.note
        if let seed = options.seed {
            self.seed = seed
            seedNote = "命令行 --seed"
        } else if let seed = snapshot?.seed {
            self.seed = seed
            seedNote = "库里引擎快照（与手机上的重放同一个种子）"
        } else {
            seed = 0
            seedNote = "库里没有快照、也没给 --seed：CUSUM 阈值的校准随机数与手机上会不同，红色日可能差一两天"
        }

        var memo = CalibrationMemo()
        if let profile = resolved.profile, !rows.isEmpty {
            let replay = Self.replay(
                rows: rows, profile: profile, seed: seed, calibrationSimulations: options.calibrationSimulations, anchor: anchor,
                cycleModel: cycleModel, memo: &memo
            )
            outputs = replay.outputs
            finalSnapshot = replay.snapshot
        } else {
            outputs = nil
            finalSnapshot = nil
        }
        calibrationMemo = memo
    }

    /// The full replay of section 3 on other rows (section 14's counterfactual): the same profile, seed, calibration budget,
    /// anchor and cycle model. nil without a profile or rows. `memo` starts as the caller's copy of `calibrationMemo`.
    func replay(_ rows: [FeatureRow], memo: inout CalibrationMemo) -> [DailyEngineOutput]? {
        guard let profile, !rows.isEmpty else { return nil }
        return Self.replay(
            rows: rows, profile: profile, seed: seed, calibrationSimulations: options.calibrationSimulations, anchor: anchor,
            cycleModel: cycleModel, memo: &memo
        ).outputs
    }

    /// `EngineRunner.replay` as `EngineService` runs it: production's phase rule decides whether the engine reads the anchor or
    /// the cycle model. The memo changes no result (`CalibrationMemo`), only skips calibrations already made.
    private static func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, calibrationSimulations: Int, anchor: MenstrualAnchor?,
        cycleModel: CycleModel?, memo: inout CalibrationMemo
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        let anchored = MenstrualTuning.production.phaseRule == .anchoredCycle
        return EngineRunner.replay(
            rows: rows, profile: profile, seed: seed, calibrationSimulations: calibrationSimulations,
            anchor: anchored ? nil : anchor, cycle: anchored ? cycleModel : nil, memo: &memo
        )
    }

    /// Apple 日聚合按 cycleID 建字典；同一周期多条时取后一条（与 `EngineService.loadInputs` 同一约定）。
    static func dailiesByCycle(_ dailies: [AppleDailyRecord]) -> [CycleID: AppleDailyRecord] {
        Dictionary(dailies.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, newer in newer })
    }

    /// 命令行覆盖优先，其次快照；性别与年龄缺一不可。
    /// 夜间来源取快照的；没有快照时看库里最新的周期是不是 Apple 夜（`aw-`，与 `SeriesInputsAssembler` 同一判法）。负荷用法与
    /// `UserProfileBuilder` 同一规则：Apple 档案取生产的 `appleLoadProduction`、WHOOP 为 `.off`——重放用的是当前引擎，快照里旧版本的负荷用法不沿用
    ///（车道 I；之前这里丢了这两项，只戴 Apple Watch 的人按 WHOOP 的布局重放）。
    static func resolveProfile(
        options: InspectOptions, snapshotProfile: UserProfile?, latestCycleIsAppleNight: Bool = false
    ) -> (profile: UserProfile?, note: String) {
        guard let sex = options.sex ?? snapshotProfile?.sex,
              let age = options.ageYears ?? snapshotProfile?.ageYears,
              age.isFinite, age >= 0 else {
            return (nil, "缺：库里没有可解的引擎快照，也没给 --sex / --age；引擎重放与年龄两节跳过")
        }
        let overridden = options.sex != nil || options.ageYears != nil || options.isRegularlyTrained != nil
        let nightSource = snapshotProfile?.nightSource ?? (latestCycleIsAppleNight ? .appleWatch : .whoop)
        let profile = UserProfile(
            sex: sex,
            ageYears: age,
            isRegularlyTrained: options.isRegularlyTrained ?? snapshotProfile?.isRegularlyTrained ?? false,
            menstrualCycleLengthDays: snapshotProfile?.menstrualCycleLengthDays,
            nightSource: nightSource,
            appleLoad: nightSource == .appleWatch ? EngineParameters.Covariates.appleLoadProduction : .off
        )
        let source = snapshotProfile == nil ? "命令行" : (overridden ? "库里引擎快照 + 命令行覆盖" : "库里引擎快照")
        return (profile, source)
    }
}
