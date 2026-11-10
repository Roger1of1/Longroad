import Experiment
import Foundation
import Ingestion
import Insights
import ModelEngine
import SceneEngine
import Storage
import VitalsCore

/// 从一份库里读出来的全部东西（值类型，读完即与容器脱钩）。报告只看它，不再碰库。
public struct InspectDataset: Sendable {
    /// 库里的全部周期，按 `start` 升序。
    public let cycles: [CycleRecord]
    /// 库里的全部睡眠（含小睡），按 `start` 升序。
    public let sleeps: [SleepRecord]
    /// 库里周期的 recovery，按 cycleID 键控（没有周期的孤儿 recovery 不在这里，只计入 `rawCounts`）。
    public let recoveries: [CycleID: RecoveryRecord]
    /// Apple 白天聚合，按窗口起点升序。
    public let appleDailies: [AppleDailyRecord]
    /// 结算行，按结算时刻升序。
    public let settlements: [DailySettlementSnapshot]
    /// `degraded` 事件（`DegradationDetail` 解码后），按记录时刻升序；解不开的只计数。
    public let degradedEvents: [DegradedEvent]
    /// `degraded` 事件里 `detail` 解不开的条数。
    public let undecodableDegradedEvents: Int
    /// 事件表总行数。
    public let eventCount: Int
    /// 各种原始观测的行数（按 `ObservationKind.rawValue`，含解不开载荷的行）。
    public let rawCounts: [String: Int]
    /// 库里的引擎快照（`_snapshot` 行）。没有这一行时 nil。
    public let storedSnapshot: StoredSnapshot?
    /// 库文件本身的情况（WAL 是否在、schema 标记、怎么打开的）。测试直接喂 `VitalsStore` 时是 `.inMemory`。
    public let source: StoreSource
    /// 手机上的用户设置（App Group UserDefaults 的 plist，不在库里；与库一起拷下来）。没有时是默认值，`origin` 说明原因。
    public let settings: InspectSettings
    /// `ageWeekly` 事件（按记录时刻升序；解不开的跳过）。第 5 节读其中的 VO2 max 高温剔除留痕与个体 SD（阶段 7 Task 7：Apple 锻炼不落库，
    /// 剔除只能从手机当时的记录里看）。
    public let ageWeeklyEvents: [AgeWeeklyEvent]
    /// `activityEquivalents` 事件（按记录时刻升序；解不开的跳过）。第 5 节的非步数当量天数占比（阶段 7 Task 7）。
    public let activityEvents: [ActivityEquivalentsEvent]
    /// 阶段 7 Task 19：每个周期此刻有效的每日报告（`dailyReport` 事件的最后一条，`DailyReportLog`），按当地日升序。
    public let dailyReports: [DailyReport]
    /// 每个周期的 `dailyReport` 事件条数（修正、补齐、升版重算都会多一条），键是周期号。
    public let dailyReportEventCounts: [String: Int]
    /// 记过「档上过屏」的周期数（`dailyReportShown`）。
    public let reportShownCycles: Int
    /// 阶段 7 Task 26：精神预报的记分卡（`forecastScorecard` 事件，按评分截止升序；解不开的跳过）。第 6 节读最新一张。
    public let forecastScorecards: [ForecastScorecard]
    /// 精神预报的校准运行记录（`forecastCalibration` 事件，按运行时刻升序；解不开的跳过）：第 6 节的参数轨迹。
    public let forecastCalibrationRuns: [ForecastCalibrationRun]
    /// 精神预报标签的条数：会话自评（`forecastLabel`）与感觉打卡（`forecastCheckInLabel`）。
    public let forecastSessionLabelCount: Int
    public let forecastCheckInLabelCount: Int
    /// Forecast labels by outcome (research handoff LP2), every stored label once (before the per-slot overwrite), with the meaning
    /// of pre-3.7.0 payloads recovered the same way as the weekly job (`ForecastLabelRecovery`). Only `.energy` calibrates.
    public let forecastLabelOutcomeCounts: [ForecastLabelOutcome: Int]
    /// 阶段 7 Task 24：每一周此刻有效的周报 v2（`weeklyDigest` 事件里同一周的最后一条），按周序号升序。
    public let weeklyDigests: [WeeklyDigest]
    /// 阶段 7 Task 25：每一周此刻有效的一次行为关联（`behaviorAssociations` 事件里同一周的最后一条），按周序号升序。
    public let associationRuns: [BehaviorAssociationRun]
    /// 感觉打卡的一致率报告（R-P7-40，`feelAgreement` 事件里同一周的最后一条），按周序号升序；第 12 节读（校准清单第 57 条）。
    public let feelAgreementReports: [FeelAgreementReport]
    /// 阶段 7 Task 15：身体不适标签（用户标的 `userStateTag` 事件折叠 + 导入 journal 的「生病」，`UserStateTagSources.all`），建行时打 FEELING_UNWELL。
    public let userStateTags: [UserStateTag]
    /// 车道 I：库里的全部 Apple 夜（`appleNight` 原始观测）。只戴 Apple Watch 时周期、睡眠、恢复已经按 WHOOP 的形状进了上面几张表
    ///（`AppleNightlyReader` 经结算与回填落库），这里只为换表时刻（`AppleNightAssembler.deviceChanges`，与 `HardwareChanges.all` 同一口径）。
    public let appleNights: [AppleNightRecord]
    /// 阶段 7 T28：库里的每周实验分析（`experimentAnalysis` 事件，经 `ExperimentCodec`），按记录顺序；解不开的跳过。
    /// 第 12 节只读最后一份的有效性门（按臂的完成率与应答率，实机第 32 项）。
    public let experimentAnalyses: [ExperimentAnalysis]
    /// 车道 I T32 缺口 ②：换夜间来源的时间线（`VitalsStore.nightSourceTimeline()`）。上面的周期与睡眠已经按它取舍过（读的一侧只留生效来源）；
    /// 这里为硬件更换按来源归段（与 `HardwareChanges.all` 同一口径）与第 13 节列出换了几次。
    public let nightSourceTimeline: NightSourceTimeline
    /// LP3: issued energy forecasts (`issuedForecast` events, ascending by issue time; undecodable ones skipped), made whole with
    /// their sleep histories (31 October 2026). Section 6d.
    public let issuedForecasts: [IssuedForecast]
    /// LP3: explicit energy answers of check-ins (`feelCheckIn` events with an energy answer; feeling-only ones excluded). Section 6d.
    public let energyResponses: [EnergyResponse]
    /// How the issued forecasts are stored (sleep histories, embedded inputs, bytes). Section 6d.
    public let issuedForecastStorage: IssuedForecastStorage
    /// LP2's typed energy record: every decodable check-in (`feelCheckIn` events, in record order), with its questions, surface and
    /// exposure. Section 6d.
    public let feelCheckIns: [FeelCheckIn]
    /// Check-in label events that link to their check-in (`ForecastLabel.checkInID`, 31 October 2026). Section 6d.
    public let linkedCheckInLabelCount: Int
    /// LP6 trial analysis (`lr-inspect lp6`, protocol section 14): when each `issuedForecast` and `feelCheckIn` event that could not
    /// be decoded was recorded (the analysis counts them by period). It reads `feelCheckIns` above for the energy answers and their
    /// entry surface.
    public let undecodableTrialEventTimes: [Date]
    public var undecodableTrialEvents: Int { undecodableTrialEventTimes.count }
    /// EV-1: issued-readiness records, one per cycle (the earliest, `IssuedReadinessLog.records`), in issue order. Section 12.
    public let issuedReadiness: [IssuedReadiness]
    /// Every `issuedReadiness` event, including duplicates per cycle and undecodable ones. Section 12.
    public let issuedReadinessEventCount: Int
    /// Cycles with a `dailyReportShown` mark but no issued-readiness record (marked before EV-1, or the record was refused). Section 12.
    public let shownCyclesWithoutIssuedReadiness: Int
    /// The figure's daily age as the phone's settlements recorded it (shadow, 10 November 2026), one per cycle (the earliest,
    /// `FigureAgeShadowLog.records`), in recording order. Section 17.
    public let figureAgeShadows: [FigureAgeShadow]
    /// Every `figureAgeShadow` event, including duplicates per cycle and undecodable ones. Section 17.
    public let figureAgeShadowEventCount: Int

    public init(
        cycles: [CycleRecord], sleeps: [SleepRecord], recoveries: [CycleID: RecoveryRecord],
        appleDailies: [AppleDailyRecord], settlements: [DailySettlementSnapshot],
        degradedEvents: [DegradedEvent], undecodableDegradedEvents: Int, eventCount: Int,
        rawCounts: [String: Int], storedSnapshot: StoredSnapshot?, source: StoreSource,
        settings: InspectSettings = .notProvided,
        ageWeeklyEvents: [AgeWeeklyEvent] = [], activityEvents: [ActivityEquivalentsEvent] = [],
        dailyReports: [DailyReport] = [], dailyReportEventCounts: [String: Int] = [:], reportShownCycles: Int = 0,
        forecastScorecards: [ForecastScorecard] = [], forecastCalibrationRuns: [ForecastCalibrationRun] = [],
        forecastSessionLabelCount: Int = 0, forecastCheckInLabelCount: Int = 0,
        forecastLabelOutcomeCounts: [ForecastLabelOutcome: Int] = [:],
        weeklyDigests: [WeeklyDigest] = [], associationRuns: [BehaviorAssociationRun] = [],
        feelAgreementReports: [FeelAgreementReport] = [],
        userStateTags: [UserStateTag] = [], appleNights: [AppleNightRecord] = [], experimentAnalyses: [ExperimentAnalysis] = [],
        nightSourceTimeline: NightSourceTimeline = .empty,
        issuedForecasts: [IssuedForecast] = [], energyResponses: [EnergyResponse] = [],
        issuedForecastStorage: IssuedForecastStorage = IssuedForecastStorage(), feelCheckIns: [FeelCheckIn] = [],
        linkedCheckInLabelCount: Int = 0, undecodableTrialEventTimes: [Date] = [],
        issuedReadiness: [IssuedReadiness] = [], issuedReadinessEventCount: Int = 0, shownCyclesWithoutIssuedReadiness: Int = 0,
        figureAgeShadows: [FigureAgeShadow] = [], figureAgeShadowEventCount: Int = 0
    ) {
        self.figureAgeShadows = figureAgeShadows
        self.figureAgeShadowEventCount = figureAgeShadowEventCount
        self.issuedReadiness = issuedReadiness
        self.issuedReadinessEventCount = issuedReadinessEventCount
        self.shownCyclesWithoutIssuedReadiness = shownCyclesWithoutIssuedReadiness
        self.issuedForecasts = issuedForecasts
        self.energyResponses = energyResponses
        self.issuedForecastStorage = issuedForecastStorage
        self.feelCheckIns = feelCheckIns
        self.linkedCheckInLabelCount = linkedCheckInLabelCount
        self.undecodableTrialEventTimes = undecodableTrialEventTimes
        self.appleNights = appleNights
        self.nightSourceTimeline = nightSourceTimeline
        self.experimentAnalyses = experimentAnalyses
        self.forecastScorecards = forecastScorecards
        self.forecastCalibrationRuns = forecastCalibrationRuns
        self.forecastSessionLabelCount = forecastSessionLabelCount
        self.forecastCheckInLabelCount = forecastCheckInLabelCount
        self.forecastLabelOutcomeCounts = forecastLabelOutcomeCounts
        self.dailyReports = dailyReports
        self.weeklyDigests = weeklyDigests
        self.associationRuns = associationRuns
        self.feelAgreementReports = feelAgreementReports
        self.userStateTags = userStateTags
        self.dailyReportEventCounts = dailyReportEventCounts
        self.reportShownCycles = reportShownCycles
        self.cycles = cycles
        self.sleeps = sleeps
        self.recoveries = recoveries
        self.appleDailies = appleDailies
        self.settlements = settlements
        self.degradedEvents = degradedEvents
        self.undecodableDegradedEvents = undecodableDegradedEvents
        self.eventCount = eventCount
        self.rawCounts = rawCounts
        self.storedSnapshot = storedSnapshot
        self.source = source
        self.settings = settings
        self.ageWeeklyEvents = ageWeeklyEvents
        self.activityEvents = activityEvents
    }

    /// 一条 `degraded` 事件。
    public struct DegradedEvent: Sendable, Equatable {
        public let recordedAt: Date
        public let cycleID: String
        public let key: String
        public let reason: String

        public init(recordedAt: Date, cycleID: String, key: String, reason: String) {
            self.recordedAt = recordedAt
            self.cycleID = cycleID
            self.key = key
            self.reason = reason
        }
    }

    /// 库里 `_snapshot` 行：引擎版本与解码结果（解不开时 `snapshot` 为 nil、`decodeError` 给原因）。
    public struct StoredSnapshot: Sendable {
        public let engineVersion: String
        public let snapshot: EngineSnapshot?
        public let decodeError: String?

        public init(engineVersion: String, snapshot: EngineSnapshot?, decodeError: String?) {
            self.engineVersion = engineVersion
            self.snapshot = snapshot
            self.decodeError = decodeError
        }
    }

    /// 库文件的来源与打开方式。
    public struct StoreSource: Sendable, Equatable {
        /// 用户给的目录（报告里原样显示）；内存库为 nil。
        public let directory: String?
        public let hasWAL: Bool
        public let hasSHM: Bool
        /// schema 标记文件的内容（如 `4.0.0`）；缺失为 nil。
        public let schemaMarker: String?
        /// 打开方式的说明（只读容器 / 在临时副本上迁移后打开）。
        public let openMode: String

        public init(directory: String?, hasWAL: Bool, hasSHM: Bool, schemaMarker: String?, openMode: String) {
            self.directory = directory
            self.hasWAL = hasWAL
            self.hasSHM = hasSHM
            self.schemaMarker = schemaMarker
            self.openMode = openMode
        }

        /// 测试直接喂 `VitalsStore`（内存库）时的来源。
        public static let inMemory = StoreSource(
            directory: nil, hasWAL: true, hasSHM: true, schemaMarker: nil, openMode: "直接读 VitalsStore（内存库）"
        )
    }
}
