import Foundation
import ModelEngine

// 本文件：`EngineService` 写进事件日志的三种 `detail` 形状（同一外部契约——事件表 `kind` / `detail`——的一组同构映射）。
// `engineRun` 的 detail 直接是 `DailyEngineOutput` 的 JSON，不在这里；`degraded` 用 Storage 的 `DegradationDetail`。
// 阶段 3 的周报 / AgeEngine 与 Task 18 的导入器按这些类型解码。

/// 为什么这次运行是全量重放而不是推进一天。
public enum EngineReplayReason: String, Sendable, Codable {
    /// No snapshot in the store (first run, or after the data was deleted).
    case noSnapshot
    /// 快照行在，但 JSON 解不开（写坏了，或布局变了却没升版本）。
    case undecodableSnapshot
    /// 快照的 `engineVersion` ≠ `ModelEngine.version`。
    case versionChanged
    /// app 当前 `UserProfile` ≠ `snapshot.profile`（R-14-2：周期长度 28 → 30 改变状态布局，别处没有任何降级信号）。
    case profileChanged
    /// 服务的种子 ≠ `snapshot.seed`：导入备份把装机种子换回了原装机的（`EngineSeed`），或导入前就在跑的旧引擎事后写回了旧种子的快照。
    /// 与 `profileChanged` 同级——增量路径的 `advance` 从快照里取种子（R-10-2），会带着旧种子一直推进下去，校准阈值与原装机的不再逐位相同。
    case seedChanged
    /// 已处理过的行（`rows[0...lastDayIndex]`）上的硬件更换标记 ≠ `snapshot.hardwareChangeDays`：用户在设置里改了 WHOOP 换设备日期
    ///（阶段 4 Task 4）。与 `profileChanged` 同级——增量路径只推进新行，看不见旧行的标记变了。
    case hardwareChangesChanged
    /// 这次的假日表（`HolidayTableIdentity`：区域 + 覆盖年份 + 休息日与调休日）≠ 上次运行用的，或库里还没记过：居住地改了、
    /// 发版更新了 `Holidays.json`（阶段 4 收口，裁定 R4-C-1）。与 `hardwareChangesChanged` 同级——增量路径只让新行用新表。
    case holidayTableChanged
    /// 调用方要求：已处理过的行多了新观测（目标之前的周期 `.replaced`、回看窗内别的睡眠被编辑、Apple 日聚合有新内容），
    /// 或目标已结算而它自己的记录被来源重算（承接清单 I1）。
    case forced
    /// 快照的 `lastCycleID` 在行里的下标 ≠ `lastDayIndex`（回填插入了更早的周期，或它被删了）。
    case historyChanged
    /// 目标周期的下标 ≤ `lastDayIndex`（同日重跑：临时→正式、修正、I1）。
    case targetAlreadyProcessed
    /// 月经周期模型（经期起点、生殖健康区间、档案周期长）的变化影响到已处理过的夜（阶段 7 Task 12，裁定 R-P7-21）：晚登记一次开始、
    /// 改了过去的起点、区间变了。从最早受影响夜之前的检查点续跑（没有就全量重放），为重算过的每一天重写 engineRun（旧天的 LUTEAL 与数值变了）。
    case menstrualAnchorChanged
    /// 身体不适标签（用户标的、导入 journal 的「生病」）的变化改到了已处理过的夜（阶段 7 Task 15，裁定 R-P7-25）：补标过去、改了结束日、删掉。
    /// 与 `menstrualAnchorChanged` 同一机制：从最早受影响行之前的检查点续跑（没有就全量重放），为重算过的每一天重写 engineRun。
    case userStateTagsChanged
    /// The processed rows' observations no longer match the digest the snapshot stored with them, or the snapshot has none (written
    /// before 30 October 2026): a change the caller did not report, for instance because the process died between the ingest and
    /// the run (`EngineService` type doc, "The snapshot's digest of the processed rows"). Resumes from the latest checkpoint whose
    /// own digest still matches, or replays in full; an observation change, so events are written as for `forced`.
    case processedRowsChanged

    /// 语义性重放（阶段 4 收口裁定）：引擎版本、档案、种子、换设备日期、假日表——计算的**口径**变了，已处理过的每一天按新口径的输出
    /// 都可能与上次不同，所以这次为全部天重写 `engineRun`（`EngineService` 类型注释「事件」）。月经周期变化（阶段 7 Task 12）与身体不适标签的变化（Task 15）同此，
    /// 从检查点续跑时重写的是续跑算过的每一天（最早受影响夜之前的天输出不变）。其余理由是**观测**变了（或没有快照可比），
    /// 变化之前的天输出不变，照 R-17-2 只写新天。
    public var rewritesAllEngineRuns: Bool {
        switch self {
        case .versionChanged, .profileChanged, .seedChanged, .hardwareChangesChanged, .holidayTableChanged, .menstrualAnchorChanged,
             .userStateTagsChanged:
            true
        case .noSnapshot, .undecodableSnapshot, .forced, .historyChanged, .targetAlreadyProcessed, .processedRowsChanged:
            false
        }
    }
}

/// `kind == "engineReplay"` 的 detail：一次全量重放（或从检查点续跑）的摘要（R-17-2）。
public struct EngineReplayEvent: Sendable, Equatable, Codable {
    public let engineVersion: String
    public let reason: EngineReplayReason
    /// 这次运行建的行数（= 目标下标 + 1）。
    public let rows: Int
    /// 这次真正逐日算过的 dayIndex 区间：全量重放 `from` 恒为 0；从检查点续跑是检查点的下一行。
    public let from: Int
    public let to: Int
    /// 重放前快照的 `lastDayIndex`；没有快照或解不开时为 nil。
    public let previousLastDayIndex: Int?
    /// 阶段 3 Task 11 导入去重（承接清单第一节第 2 条）：`noSnapshot` 重放时库里已有 `engineRun` 事件、因此本次
    /// **没有**重写 engineRun / finding / degraded 的周期数。其它理由的重放恒为 0。旧事件没有这个键 → 解码为 0。
    public let skippedEventCycles: Int
    /// 审查第三步 S1：从检查点续跑时是那份检查点最后处理的行（`from − 1`），全量重放为 nil（键不出现，旧事件字节不变）。
    /// `reason` 仍是触发它的理由（`forced` / `targetAlreadyProcessed`）：续跑与全量重放的结果逐位相同，区别只在算了多少天。
    public let resumedFromCheckpoint: Int?

    public init(
        engineVersion: String, reason: EngineReplayReason, rows: Int, from: Int, to: Int,
        previousLastDayIndex: Int?, skippedEventCycles: Int = 0, resumedFromCheckpoint: Int? = nil
    ) {
        self.engineVersion = engineVersion
        self.reason = reason
        self.rows = rows
        self.from = from
        self.to = to
        self.previousLastDayIndex = previousLastDayIndex
        self.skippedEventCycles = skippedEventCycles
        self.resumedFromCheckpoint = resumedFromCheckpoint
    }

    private enum CodingKeys: String, CodingKey {
        case engineVersion, reason, rows, from, to, previousLastDayIndex, skippedEventCycles, resumedFromCheckpoint
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            engineVersion: try container.decode(String.self, forKey: .engineVersion),
            reason: try container.decode(EngineReplayReason.self, forKey: .reason),
            rows: try container.decode(Int.self, forKey: .rows),
            from: try container.decode(Int.self, forKey: .from),
            to: try container.decode(Int.self, forKey: .to),
            previousLastDayIndex: try container.decodeIfPresent(Int.self, forKey: .previousLastDayIndex),
            skippedEventCycles: try container.decodeIfPresent(Int.self, forKey: .skippedEventCycles) ?? 0,
            resumedFromCheckpoint: try container.decodeIfPresent(Int.self, forKey: .resumedFromCheckpoint)
        )
    }
}

/// `finding` 事件属于哪一层。
public enum EngineFindingLayer: String, Sendable, Codable {
    case longTerm
    case behavior
}

/// `kind == "finding"` 的 detail：一条检测器发现，`layer` 说明哪个字段非 nil。
public struct EngineFindingEvent: Sendable, Equatable, Codable {
    public let dayIndex: Int
    public let layer: EngineFindingLayer
    public let longTerm: LongTermFinding?
    public let behavior: BehaviorFinding?
    /// 发现所在周期（第 `dayIndex` 行）的开始时刻——发现「发生」的时刻，与事件的 `recordedAt`（写库时刻）不同：
    /// 首次回填的全量重放此刻才把 90 天历史里的发现一次写进来。周报的「4 周作废」按它判龄（阶段 4 收口，`WeeklyDigestPolicy`）。
    /// 占位行也有（它的名义开始时刻）。这一版之前落的事件没有这个键，解出 nil（合成编码对 nil 不写键，旧事件字节不变）。
    public let cycleStart: Date?

    public init(
        dayIndex: Int, layer: EngineFindingLayer, longTerm: LongTermFinding?, behavior: BehaviorFinding?, cycleStart: Date? = nil
    ) {
        self.dayIndex = dayIndex
        self.layer = layer
        self.longTerm = longTerm
        self.behavior = behavior
        self.cycleStart = cycleStart
    }
}
