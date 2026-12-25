import Foundation
import FocusSession
import VitalsCore

/// 规划一场会话所需的全部外部事实（Task 8 的 `ExperimentContextBuilder` 在会话开始时组装）。纯值，计划只读它与会话 id、起点。
public struct ExperimentContext: Sendable, Equatable {
    /// 设置里的实验开关（`AppPreferences.experimentEnabled`）。
    public let enabled: Bool
    /// 装机种子（`EngineSeed`）：随机化的一部分输入，永不改变。
    public let seed: UInt64
    public let kind: FocusKind
    /// 今晨状态档（坡度）；nil = 缺失（节奏按 Steady）。记入单元作分析的协变量。
    public let statusTier: StatusTier?
    /// 今晨急性候选（`DailyEngineOutput.acuteIsYellow`，R2 黄）是否激活。
    public let acuteCandidateActive: Bool
    /// 用户在设置里给该档的覆盖节奏（`RhythmOverrides[tier]`）；nil = 没覆盖。
    public let userOverride: Rhythm?
    /// `start(kind:rhythm:)` 显式传入的节奏（快捷指令）；nil = 没传。
    public let explicitRhythm: Rhythm?
    /// How long the focus button said the first stretch would be, when it was pressed ("Focus 40 min", D-UI-25); nil: the session was
    /// begun somewhere that names no minutes (the widget, Siri). The day's hill can be settled between the button's reading of it and
    /// the press; what the person was told holds.
    public let firstReadingMinutes: Int?
    /// 该档的个人默认节奏（`PersonalRhythm.personalDefault(tier:modes:)`：规格 10.5 的表节奏，已定案的因子换成赢家；不含用户覆盖）：
    /// 跳过时的兜底，也是 `tableDefault` 因子的取值来源（回表的因子在个人默认里就是表值）。阶段 4 Task 10 之前是 `Rhythm.standard(for: tier)`，
    /// 没有定案的因子时两者相同。
    public let tableRhythm: Rhythm
    /// 各因子的处理方式（Task 10 的生命周期给）；缺键 = `randomized`。
    public let factorModes: [ExperimentFactor: FactorMode]
    /// 计划时会话开始所在的引擎行 id（真实周期或占位行，阶段 4 收口 R4-C-3；库里没有为 ""）：计划用它的最新引擎输出判急性候选、取当日标签；
    /// 写进单元只作审计（分析按 `plannedStart` 重新定位周期，见 `ExperimentUnit.cycleID`）。
    public let cycleID: String
    /// 开始时当日的上下文标签（只作审计；合格判定用分析时的最新标签）。
    public let dayLabels: Set<ContextLabel>
    /// 会话当地日是否休息日（Task 3 的日历判定）；nil = 不可得。
    public let isRestDay: Bool?
    /// app 日历的时区在会话开始时刻的 UTC 偏移（秒）；写进单元供分析归日（`ExperimentUnit.timezoneOffset`）。nil = 不记。
    public let timezoneOffset: TimeInterval?
    /// 走动段开始时是否提示一键自评（阶段 7 Task 8）：设置里的自评开关（`AppPreferences.selfRatingEnabled`）。关掉时提示决定照样写进
    /// 单元，但 π 记 0、不提示（裁定 R-P7-B2：与臂无关的会话级事实，不破坏 MCAR）。
    public let segmentPromptsEnabled: Bool

    public init(
        enabled: Bool,
        seed: UInt64,
        kind: FocusKind,
        statusTier: StatusTier?,
        acuteCandidateActive: Bool,
        userOverride: Rhythm?,
        explicitRhythm: Rhythm?,
        tableRhythm: Rhythm,
        factorModes: [ExperimentFactor: FactorMode] = [:],
        cycleID: String,
        dayLabels: Set<ContextLabel>,
        isRestDay: Bool?,
        timezoneOffset: TimeInterval? = nil,
        segmentPromptsEnabled: Bool = true,
        firstReadingMinutes: Int? = nil
    ) {
        self.enabled = enabled
        self.seed = seed
        self.kind = kind
        self.statusTier = statusTier
        self.acuteCandidateActive = acuteCandidateActive
        self.userOverride = userOverride
        self.explicitRhythm = explicitRhythm
        self.tableRhythm = tableRhythm
        self.factorModes = factorModes
        self.cycleID = cycleID
        self.dayLabels = dayLabels
        self.isRestDay = isRestDay
        self.timezoneOffset = timezoneOffset
        self.segmentPromptsEnabled = segmentPromptsEnabled
        self.firstReadingMinutes = firstReadingMinutes
    }

    /// 该因子的处理方式；缺键为 `randomized`。
    public func mode(for factor: ExperimentFactor) -> FactorMode {
        factorModes[factor] ?? .randomized
    }

    /// 跳过随机化时整场用的节奏：显式 > 用户覆盖 > 表。
    public var fallbackRhythm: Rhythm {
        explicitRhythm ?? userOverride ?? tableRhythm
    }
}
