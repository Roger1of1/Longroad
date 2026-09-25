import Foundation
import FocusSession
import VitalsCore

/// 一个实验单元 = 读书专注里的一个读段 k（规格 9.2「合格单位」「逐段入库字段」）。
///
/// 计划时写的字段是 `let`（会话开始时由 `ExperimentPlanner` 一次定下，之后不变）；结束、自评、迟到补填时写的是 `var`（Task 8）。
/// 两个处理：W_k = 紧挨在读段 k 前面的走动段是否 10 分钟（k = 0 无），I_k = 读段 k 自己是否 25 分钟。
/// 持久化只经 `ExperimentCodec`（Storage 以不透明 JSON 存，不 import 本包）；可选字段缺键解出 nil，新增字段一律可选。
public struct ExperimentUnit: Sendable, Equatable, Codable {

    // MARK: - 计划时写

    public let sessionID: UUID
    /// 读段序号 k（0 起，只数读段）。
    public let readingIndex: Int
    /// 预排读段的起止（`plannedSegments` 的读段；兜底截断的末段也出单元，终点即兜底时刻）。
    public let plannedStart: Date
    public let plannedEnd: Date
    /// 分到的读段分钟数（节奏值，不因兜底截断而变）。
    public let assignedReadingMinutes: Int
    /// 读段前那个走动段的分钟数；k = 0 为 nil。
    public let walkBeforeMinutes: Int?
    /// W_k 的 P(high)：0.5 随机、1 / 0 固定赢家、nil 不在实验里（跳过、回表、k = 0、超出预抽对数）。
    public let pWalk: Double?
    /// I_k 的 P(high)，记法同 `pWalk`。
    public let pInterval: Double?
    /// W_k：前一走动段是否 10 分钟；不在实验里为 nil。
    public let walkBeforeHigh: Bool?
    /// I_k：本读段是否 25 分钟；不在实验里为 nil。
    public let intervalHigh: Bool?
    /// carryover 协变量 A_{k−1} 的走动分量 W_{k−1}（上一单元的 `walkBeforeHigh`）。
    public let carryWalkHigh: Bool?
    /// carryover 协变量 A_{k−1} 的间隔分量 I_{k−1}（上一单元的 `intervalHigh`）。
    public let carryIntervalHigh: Bool?
    /// 本场不随机化的原因；nil = 本场按因子模式规划（至少一个因子随机，或都已结论）。
    public let skipReason: SkipReason?
    /// 开始时的今晨状态档（坡度，分析的协变量）。
    public let statusTier: StatusTier?
    /// 计划时会话开始所在的引擎行（真实周期或占位行，阶段 4 收口 M1、R4-C-3；库里没有为 ""）。**只作审计**：分析按 `plannedStart`
    /// 在分析时的周期表里重新定位（`AnalysisInputs.unitCycleID`）——结算前开的会话、当时还没落库的周期都以分析时为准。
    public let cycleID: String
    /// 开始时当日的上下文标签（排序后的 rawValue）。只作审计：合格判定用分析时的最新标签（EXOGENOUS 次夜才改标）。
    public let labelsAtStart: [String]
    /// 会话当地日是否休息日（分析的协变量）；nil = 不可得。
    public let isRestDay: Bool?
    /// 计划时 app 日历的时区在会话开始时刻的 UTC 偏移（秒，东为正；阶段 4 收口）。分析按它把单元归到当地日与周，
    /// 之后换时区、重启都不改变历史单元的日序号。本字段之前落库的单元解出 nil，分析回退到 app 当前的日历。
    public let timezoneOffset: TimeInterval?
    /// 走动段开始时的一键自评提示决定（阶段 7 Task 8，裁定 R-P7-9）：计划时按与臂无关的独立流一次算好（`SegmentPromptPolicy`）。
    /// nil = 这个读段后面没有发通知的走动段（兜底截断的末段、超出通知上限的段；裁定 R-P7-B1），或本字段之前落库的单元——都不可能被提示，
    /// 不进主分析集。
    public let promptDecision: PromptDecision?

    // MARK: - 结束 / 自评 / 补填时写

    /// 读段实际读了多少分钟（按会话结束与兜底截断；没开始为 0）。
    public var effectiveMinutes: Double?
    /// 本单元所在的会话是否被 3 小时兜底截断（**整场口径**，裁定 R4-7-1）：兜底收尾那场的每个读段都记 true，不只是被截的末段。
    public var truncatedByTimeout: Bool?
    /// 自评 1–5（`SelfRating.rawValue`）。
    public var rating: Int?
    public var ratingAt: Date?
    /// 自评距读段结束的分钟数（结束在走动段内 = 走动已过的分钟）。
    public var ratingDelayMinutes: Double?
    public var ratingSource: RatingSource?
    /// 段心率抬升（bpm，`SegmentHeartRate`）。
    public var hrElevationBPM: Double?
    /// 段心率桶覆盖率 [0, 1]。
    public var hrCoverage: Double?
    /// 算 `hrElevationBPM` 用的 HR_base（bpm，Task 8）：结束时取一次，迟到补填沿用同一个值，抬升前后可比；不可得为 nil。
    public var hrBaselineBPM: Double?
    /// 心率结局定稿时刻（覆盖 ≥ 60% 或迟到补填窗口到期）。
    public var hrFinalizedAt: Date?
    /// 前一走动段的步数。
    public var walkBeforeSteps: Double?
    /// 前一走动段是否采纳（步数 ≥ 80 × 段长分钟）。
    public var walkAdopted: Bool?
    /// 会话在本读段的计划终点（= 走动段开始、提示时刻）时是否仍在进行（阶段 7 Task 8）：截止 = min(结束 ?? 兜底, 兜底)，完成 ⇔ 截止 > 计划终点。
    /// 结束时由 `recordSessionEnd` 写；nil = 会话还没结束（或本字段之前落库）。会话在读段中结束 → false，该单元没被提示到。
    public var readingCompleted: Bool?
    /// 被抽中提示的单元，写下的第一次自评是不是对提示的窗内应答（`SegmentPromptPolicy.isResponse`，阶段 7 Task 8）；由 `recordRating` 写。
    /// nil = 没被抽中提示（或没有提示决定）、或还没有自评。
    public var promptAnswered: Bool?

    public init(
        sessionID: UUID,
        readingIndex: Int,
        plannedStart: Date,
        plannedEnd: Date,
        assignedReadingMinutes: Int,
        walkBeforeMinutes: Int?,
        pWalk: Double?,
        pInterval: Double?,
        walkBeforeHigh: Bool?,
        intervalHigh: Bool?,
        carryWalkHigh: Bool?,
        carryIntervalHigh: Bool?,
        skipReason: SkipReason?,
        statusTier: StatusTier?,
        cycleID: String,
        labelsAtStart: [String],
        isRestDay: Bool?,
        timezoneOffset: TimeInterval? = nil,
        promptDecision: PromptDecision? = nil,
        effectiveMinutes: Double? = nil,
        truncatedByTimeout: Bool? = nil,
        rating: Int? = nil,
        ratingAt: Date? = nil,
        ratingDelayMinutes: Double? = nil,
        ratingSource: RatingSource? = nil,
        hrElevationBPM: Double? = nil,
        hrCoverage: Double? = nil,
        hrBaselineBPM: Double? = nil,
        hrFinalizedAt: Date? = nil,
        walkBeforeSteps: Double? = nil,
        walkAdopted: Bool? = nil,
        readingCompleted: Bool? = nil,
        promptAnswered: Bool? = nil
    ) {
        self.sessionID = sessionID
        self.readingIndex = readingIndex
        self.plannedStart = plannedStart
        self.plannedEnd = plannedEnd
        self.assignedReadingMinutes = assignedReadingMinutes
        self.walkBeforeMinutes = walkBeforeMinutes
        self.pWalk = pWalk
        self.pInterval = pInterval
        self.walkBeforeHigh = walkBeforeHigh
        self.intervalHigh = intervalHigh
        self.carryWalkHigh = carryWalkHigh
        self.carryIntervalHigh = carryIntervalHigh
        self.skipReason = skipReason
        self.statusTier = statusTier
        self.cycleID = cycleID
        self.labelsAtStart = labelsAtStart
        self.isRestDay = isRestDay
        self.timezoneOffset = timezoneOffset
        self.promptDecision = promptDecision
        self.effectiveMinutes = effectiveMinutes
        self.truncatedByTimeout = truncatedByTimeout
        self.rating = rating
        self.ratingAt = ratingAt
        self.ratingDelayMinutes = ratingDelayMinutes
        self.ratingSource = ratingSource
        self.hrElevationBPM = hrElevationBPM
        self.hrCoverage = hrCoverage
        self.hrBaselineBPM = hrBaselineBPM
        self.hrFinalizedAt = hrFinalizedAt
        self.walkBeforeSteps = walkBeforeSteps
        self.walkAdopted = walkAdopted
        self.readingCompleted = readingCompleted
        self.promptAnswered = promptAnswered
    }

    /// 单元主键 `"<sessionID>#<readingIndex>"`（Storage 按它 upsert）。
    public var unitID: String {
        "\(sessionID.uuidString)#\(readingIndex)"
    }

    /// 会话结束后写 `effectiveMinutes` 与 `truncatedByTimeout`（Task 8 在各结束路径调）。口径与
    /// `FocusSessionMachine.isEligibleReadingSegment` 相同：截止 = min(end ?? 兜底, 兜底)，有效终点 = min(plannedEnd, 截止)，
    /// 有效分钟 = max(0, 有效终点 − plannedStart)；被兜底截断是**整场**的事（裁定 R4-7-1，规格 9.2「会话未被 3 小时兜底截断」）
    /// ⇔ 截止 ≥ 兜底时刻或结束原因是 `.timeout`——兜底收尾多半是忘了结束，段内是否真在读书不可信，前面完整的读段一样不合格。
    /// 会话未结束时按「将在兜底截断」写，所以只在结束后调。`session` 必须是本单元的会话（违反是调用方编程错误）。
    /// 同时写 `readingCompleted`（阶段 7 Task 8）：截止严格晚于计划终点，即会话在走动段开始（提示时刻）时仍在进行。
    public mutating func recordSessionEnd(_ session: FocusSessionState) {
        precondition(session.id == sessionID, "单元与会话不匹配")
        let cutoff = min(session.end ?? session.timeoutDate, session.timeoutDate)
        let effectiveEnd = min(plannedEnd, cutoff)
        effectiveMinutes = max(0, effectiveEnd.timeIntervalSince(plannedStart) / 60)
        truncatedByTimeout = FocusSessionMachine.endedByTimeout(session)
        readingCompleted = cutoff > plannedEnd
    }

    /// 写下一次自评（会话结束的一击与走动段的一键自评共用；阶段 7 Task 8）。首击为准：已有自评时什么也不写、返回 false。
    /// 被抽中提示的单元同时记下这一击是不是窗内应答（`promptAnswered`，`SegmentPromptPolicy.isResponse`）；没被抽中的留 nil。
    @discardableResult
    public mutating func recordRating(_ value: Int, source: RatingSource, at: Date, delayMinutes: Double) -> Bool {
        guard rating == nil else { return false }
        rating = value
        ratingAt = at
        ratingDelayMinutes = delayMinutes
        ratingSource = source
        promptAnswered = promptDecision?.prompted == true
            ? SegmentPromptPolicy.isResponse(decision: promptDecision, source: source, at: at)
            : nil
        return true
    }

    /// 被提示的单元（阶段 7 Task 8）：抽中提示，且会话在走动段开始时仍在进行（提示真的发到了）。
    public var wasPrompted: Bool {
        promptDecision?.prompted == true && readingCompleted == true
    }

    /// 主分析集的成员资格（合格判定之外的部分，阶段 7 Task 8）：被提示、有自评、且那一击是来源 `.segmentPrompt` 的窗内应答。
    public var answeredPrompt: Bool {
        wasPrompted && rating != nil && ratingSource == .segmentPrompt && promptAnswered == true
    }
}
