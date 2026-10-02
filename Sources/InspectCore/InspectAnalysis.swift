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
        let anchor = snapshot?.anchor
        self.anchor = anchor
        let cycleModel = snapshot.flatMap { $0.cycleModel ?? $0.anchor.map(CycleModel.init(legacy:)) }
        self.cycleModel = cycleModel
        // 与 `EngineService` 同一条路：生产的相位规则决定 LUTEAL 按哪一份打、引擎读哪一份。
        let anchored = MenstrualTuning.production.phaseRule == .anchoredCycle
        let unlabeled = FeatureRowBuilder.rows(
            cycles: dataset.cycles, mainSleeps: mainSleeps, recoveries: dataset.recoveries,
            appleDailies: Self.dailiesByCycle(dataset.appleDailies), labels: [:],
            holidays: holidays, hardwareChanges: settings.whoopHardwareChanges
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

        let resolved = Self.resolveProfile(options: options, snapshotProfile: snapshot?.profile)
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

        if let profile = resolved.profile, !rows.isEmpty {
            let replay = EngineRunner.replay(
                rows: rows, profile: profile, seed: seed,
                calibrationSimulations: options.calibrationSimulations, anchor: anchored ? nil : anchor,
                cycle: anchored ? cycleModel : nil
            )
            outputs = replay.outputs
            finalSnapshot = replay.snapshot
        } else {
            outputs = nil
            finalSnapshot = nil
        }
    }

    /// Apple 日聚合按 cycleID 建字典；同一周期多条时取后一条（与 `EngineService.loadInputs` 同一约定）。
    static func dailiesByCycle(_ dailies: [AppleDailyRecord]) -> [CycleID: AppleDailyRecord] {
        Dictionary(dailies.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, newer in newer })
    }

    /// 命令行覆盖优先，其次快照；性别与年龄缺一不可。
    static func resolveProfile(options: InspectOptions, snapshotProfile: UserProfile?) -> (profile: UserProfile?, note: String) {
        guard let sex = options.sex ?? snapshotProfile?.sex,
              let age = options.ageYears ?? snapshotProfile?.ageYears,
              age.isFinite, age >= 0 else {
            return (nil, "缺：库里没有可解的引擎快照，也没给 --sex / --age；引擎重放与年龄两节跳过")
        }
        let overridden = options.sex != nil || options.ageYears != nil || options.isRegularlyTrained != nil
        let profile = UserProfile(
            sex: sex,
            ageYears: age,
            isRegularlyTrained: options.isRegularlyTrained ?? snapshotProfile?.isRegularlyTrained ?? false,
            menstrualCycleLengthDays: snapshotProfile?.menstrualCycleLengthDays
        )
        let source = snapshotProfile == nil ? "命令行" : (overridden ? "库里引擎快照 + 命令行覆盖" : "库里引擎快照")
        return (profile, source)
    }
}
