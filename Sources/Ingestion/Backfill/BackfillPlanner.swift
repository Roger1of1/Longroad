import Foundation
import VitalsCore

/// 首次启动回填（规格 11.3）的纯函数部分：窗口、「已有历史」的门槛、请求额度、日聚合的目标挑选。不读时钟、不读库。
public enum BackfillPlanner {
    /// 规格 11.3：首次启动回填 90 天。
    public static let windowDays = 90
    /// WHOOP 分页每页上限（`limit=25`，与 `WhoopAPI` 同一个数）。
    public static let pageSize = 25
    /// 裁定值，规格未给：库里最早的周期早于 now − (90 − 7) 天才算「已有覆盖回填窗的历史」（换机导入过）。
    /// 容差 7 天：导入的备份停在换机前一两天、或本地已有的最早一天恰好落在窗口边上，都不值得为最前面几天的缺口再拉 13 次；
    /// 反过来库里只有最近几天（首次连接时日常路径先落的那一页、旧版本装机后跑过的几天）远达不到门槛，照样回填。（2026-09-23）
    public static let coverageToleranceDays = 7
    /// 裁定值，规格未给：HealthKit 日聚合同时在飞的周期数上限。每个周期是 5 个并发的统计查询（`HealthKitSource.appleDaily`），
    /// 4 个周期 = 20 个 healthd 往返在飞，90 个周期约 23 批；再多只是在 healthd 里排队，还会拉高后台唤醒时的内存峰值。（2026-09-23）
    /// 阶段 7 Task 4 起每个周期另有至多 4 个补充字段的查询（零步心率的步数桶、步行心率、心率恢复；推动次数没有手表来源时不发），
    /// 都是轻量的统计查询，上限不变；实机回填耗时见 `docs/field-validation.md` 第 16 项。
    public static let healthConcurrency = 4

    /// 裁定值，规格未给：同一处 WHOOP 请求连续被拒这么多次（`WhoopReadError.rejected`，每次触发一次）→ 丢掉游标、这一类从最新一页重拉。
    /// 游标是 WHOOP 的不透明串，可能过期、也可能属于断开前的另一个账号——这时 WHOOP 回 4xx，照原游标重试永远不会好。
    /// 瞬时失败（离线、超时、5xx）不计：它说明不了游标坏了。（2026-09-23）
    public static let cursorResetAfterFailures = 3
    /// 裁定值，规格未给：连续被拒这么多次 → 放弃这一类（没拉完的记截断），接着拉后面的资源。回填未完成时追赶被挡着，
    /// 回填不能因为一个坏掉的请求永远不完成；只放弃坏掉的那一类，是因为周期排在最后，放弃 recovery 不能连带丢掉周期。（2026-09-23）
    public static let abandonResourceAfterFailures = 6
    /// 裁定值，规格未给：回填后的全量重放连续失败这么多次就不再等，按没有重放完成（理由同上；插进更早周期后，
    /// 下一次结算的引擎运行会因快照的行错位自己全量重放）。（2026-09-23）
    public static let replayAttempts = 3

    /// 白天窗口径的版本（`BackfillProgress.dailyWindowRevision`）。1 = [主睡眠 end, cycle.end)；
    /// 2 = 加起床后 18 h 上限（`DayBoundary.maximumDaytimeLength`，2026-09-24）。改 `DayBoundary.daytimeWindow` 时加一，
    /// 已完成回填的库会在下一次触发按新口径重拉窗口不同的日聚合一次。
    public static let dailyWindowRevision = 2

    /// 日间静息心率补拉的版本（`BackfillProgress.restingHeartRateRevision`）。1 = 阶段 4 Task 6 起日聚合带 `restingHeartRate`
    ///（窗起点所在当地日的 Apple 日间 RHR 终值）；之前的版本落库的记录没有这个量（解出 nil），跨源一致性检查（`CrossSourceRHRCheck`）
    /// 在已装机的库上要攒满 28 天才出第一个判定。已完成回填（或不需要回填）的库在下一次触发把窗内缺它的日聚合按原窗口重拉一次。
    public static let restingHeartRateRevision = 1

    /// 来源分类重读的版本（`BackfillProgress.appleSourceRevision`）。1 = 实地核对 1（2026-09-24）：iPhone 与 Apple Watch 按样本上的设备分
    ///（`SourceAllowlist`），不再按 bundle id——真机上两者的来源都是 `com.apple.health.<UUID>`，之前 iPhone 的步速被判成手表、被只收 iPhone 的
    /// 白名单挡掉（实地 88 / 88 天没有步速），心率桶、站立与步数也混着认不出的 Apple 设备。之前落库的日聚合全部按原窗口重读一次
    ///（`appleSourceTargets`）；HealthKit 在本机，不发 WHOOP 请求。改 `SourceAllowlist` 的分类口径时加一。
    public static let appleSourceRevision = 1

    /// 日聚合补充字段重读的版本（`BackfillProgress.appleFieldsRevision`）。1 = 阶段 7 Task 4：日聚合加了五个只落库的补充字段
    ///（零步心率与桶数、步行平均心率、心率恢复、推动次数），之前落库的记录没有。库里**全部**日聚合按原窗口重读一次、**只写补充字段**
    ///（`AppleDailyRecord.withSupplementaryFields(from:)`，原有六个量不动）——引擎不读它们，不重放、不要求重结算（裁定 R-P7-G5）。
    /// 只读本机 HealthKit，不发 WHOOP 请求；断点续做同来源分类重读。加新的补充字段时加一。
    /// 2 = 阶段 7 Task 18：加了锻炼气温（`maxWorkoutTemperatureCelsius`，步行心率的高温日剔除），且零步心率（T13）、步行心率与心率恢复（T18）
    /// 进了引擎行——重读后这几项变了就记「待重放」（`BackfillService.refetch`）。
    /// 3 = 车道 I T33b（裁定 R-P7-I24）：加了白天负荷（`daytimeLoad`，手表来源的活动能量；Apple 夜间来源的行按设置填进 strain 槽），同样记待重放。
    /// 4 = 2026-10-08：加了白天 RMSSD 与它的样本数（`daytimeRMSSD`，规格 4.2「日间 HRV 只记录」；iOS 27 才有这个类型）。不进引擎，不记待重放。
    public static let appleFieldsRevision = 4

    /// 日间 RHR 补拉的目标：`restingHeartRate == nil`、窗起点落在回填窗 [now − 90 天, now) 内的日聚合，按它**自己的**窗口重拉
    ///（窗口口径的修订在它之前做完，见 `BackfillService`），按窗起点、周期号升序。
    /// 窗外的不补：跨源一致性只看最近 14 天各自的 28 日窗（至多回看 41 天），90 天已绰绰有余，更早的补了也不改变任何判定。
    /// 真的没有 Apple RHR 的日子（没戴表、当天还没定稿）重拉仍是 nil、落库 `.unchanged`——只做一次，不反复查。
    public static func restingHeartRateTargets(
        dailies: [AppleDailyRecord], now: Date
    ) -> [(cycleID: CycleID, window: Range<Date>)] {
        let backfillWindow = Self.window(endingAt: now)
        return dailies
            .filter { $0.restingHeartRate == nil && backfillWindow.contains($0.windowStart) && $0.windowStart < $0.windowEnd }
            .sorted { ($0.windowStart, $0.cycleID.rawValue) < ($1.windowStart, $1.cycleID.rawValue) }
            .map { ($0.cycleID, $0.windowStart..<$0.windowEnd) }
    }

    /// 来源分类重读的目标：库里**全部**窗口合法的日聚合（不限回填窗：步速进 DLM 的水平与长期层，老行照样影响；已装机的库至多几个月），
    /// 按它**自己的**窗口重拉（窗口口径的修订在它之前做完），按（窗起点, 周期号）升序；`after` 非 nil 时只取严格排在它之后的（断点续做）。
    /// 重读是整条 `appleDaily`：六个量一起按现行分类重算，内容没变的落库是 `.unchanged`。
    public static func appleSourceTargets(
        dailies: [AppleDailyRecord], after cursor: BackfillDailyCursor?
    ) -> [(cycleID: CycleID, window: Range<Date>)] {
        dailies
            .filter { $0.windowStart < $0.windowEnd }
            .filter { cursor?.precedes(windowStart: $0.windowStart, cycleID: $0.cycleID) ?? true }
            .sorted { ($0.windowStart, $0.cycleID.rawValue) < ($1.windowStart, $1.cycleID.rawValue) }
            .map { ($0.cycleID, $0.windowStart..<$0.windowEnd) }
    }

    /// 补充字段重读的目标：与来源分类重读同一批（库里全部窗口合法的日聚合、按各自的窗口、按（窗起点, 周期号）升序、断点之后）。
    /// 不限回填窗：T13 的白天心率基线与 T18 的心肺长期通道都要长历史（计划 Task 4「一次性重读历史日聚合」）。
    public static func appleFieldsTargets(
        dailies: [AppleDailyRecord], after cursor: BackfillDailyCursor?
    ) -> [(cycleID: CycleID, window: Range<Date>)] {
        appleSourceTargets(dailies: dailies, after: cursor)
    }

    /// 回填自己的一次性 WHOOP 请求额度 = 四类资源页数上限之和（20：睡眠 8 + recovery 4 + 周期 4 + 锻炼 4，规格 11.3「至多 20 次」）。
    /// 不计入日常 12 次。
    public static var requestAllotment: Int {
        BackfillResource.allCases.map(\.pageCap).reduce(0, +)
    }

    /// 回填窗：[now − 90 天, now)。
    public static func window(endingAt now: Date) -> Range<Date> {
        now.addingTimeInterval(-TimeInterval(windowDays) * 86_400)..<now
    }

    /// 库里有开始**早于**这个时刻的周期 → 已有覆盖回填窗的历史，不回填。
    public static func coverageThreshold(now: Date) -> Date {
        now.addingTimeInterval(-TimeInterval(windowDays - coverageToleranceDays) * 86_400)
    }

    /// 要聚合 Apple 白天窗的周期：已闭合（白天结束了）、配得到主睡眠且白天窗合法（`DayBoundary.daytimeWindow`）、库里还没有它的
    /// 日聚合**或已有的窗口与现行白天窗不同**，按开始时刻升序。主睡眠按 recovery 指向的睡眠优先配（WHOOP 自己给的答案），其次按
    /// 入睡时刻（`MainSleepIndex`，与引擎建行同一规则）。已闭合却算不出白天窗的计入 `unavailable`（截断掉的最早几天、主睡眠缺失的夜）；
    /// 已有日聚合的周期算不出窗时不计（它的记录照旧）。
    /// `existingWindows`：库里已有日聚合的周期 → 它落库时的窗口。窗口不同的来源：2026-09-24 白天窗加 18 h 上限之前落库的多日窗，
    /// 或 WHOOP 事后改了主睡眠的起床时刻——都按现行窗重拉（落库是 `.replaced`，回填据此要求重放）。
    public static func dailyTargets(
        cycles: [CycleRecord], sleeps: [SleepRecord], recoveries: [CycleID: RecoveryRecord], existingWindows: [CycleID: Range<Date>]
    ) -> (targets: [(cycleID: CycleID, window: Range<Date>)], unavailable: Int) {
        let index = MainSleepIndex(sleeps: sleeps)
        var targets: [(cycleID: CycleID, start: Date, window: Range<Date>)] = []
        var unavailable = 0
        for cycle in cycles where cycle.end != nil {
            let existing = existingWindows[cycle.cycleID]
            guard let mainSleep = index.mainSleep(for: cycle, recovery: recoveries[cycle.cycleID]),
                  let window = DayBoundary.daytimeWindow(for: cycle, mainSleep: mainSleep) else {
                if existing == nil { unavailable += 1 }
                continue
            }
            guard existing != window else { continue }
            targets.append((cycle.cycleID, cycle.start, window))
        }
        let ordered = targets.sorted { ($0.start, $0.cycleID.rawValue) < ($1.start, $1.cycleID.rawValue) }
        return (ordered.map { ($0.cycleID, $0.window) }, unavailable)
    }
}
