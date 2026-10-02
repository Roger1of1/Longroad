import Foundation
import VitalsCore

/// 采纳判定（规格 8.2「采纳信号（被动）」列与载体表；阶段 4b 计划 Task 15 规则 A）。纯函数：只看给入的值，不读时钟、不查存储；
/// 输入缺失判 `unassessable`，不判 `notAdopted`。窗口关闭后由调用方（Task 16）取输入、判一次、落一条 `actionAdoption`。
///
/// | 动作 | 窗口关闭 | 采纳 | 不可判 |
/// |---|---|---|---|
/// | A | 决定当地日 20:00 + 2 h | 会话里已采纳的走动段分钟 ≥ N，或 12:00–20:00 步数 ≥ 近 28 天同时段中位 + 0.8 × 100 N（任一成立；`actions-v1`：前一日同时段 + 100 N） | 会话那条不成立且今天步数缺或基线不足 14 天 |
/// | B | 下一个主睡眠 | 次夜入睡（当地钟点）早于 X + 15 分钟（环形差 < 15） | 次夜无主睡眠 |
/// | C | 下一个主睡眠 | 次夜入睡早于 60 日环形中位 − M/2 + 15 分钟（`actions-v1`：次夜 TST ≥ 昨夜 TST + 0.6 M） | 次夜无主睡眠或没有钟点（`actions-v1`：任一 TST 缺） |
/// | D | 决定当地日 24:00 + 2 h | 当日无锻炼；或各次训练合计 zone 1–2 ≥ 70% 且 zone 4–5 < 5 分钟 | 读不到锻炼；有训练缺区间且已知的 zone 4–5 < 5 分钟 |
/// | W | 送达 + 7 天 | 窗内 ≥ 1 次户外走 / 跑 / 徒步 ≥ 20 分钟（区间在时 zone 4–5 ≥ 15 分钟）且 ≥ 1 个合格 VO2 max 样本 | 读不到锻炼或 VO2 max |
///
/// 没投放的决定（没有字幕时窗）与 E（空行、巩固句；规格 8.2 E 的采纳信号是「—」）不判采纳：`window` 为 nil。
/// 锻炼按「一次训练」合成（同一次训练的 Apple 与 WHOOP 两条算一次，区间 Apple 优先、缺时回退 WHOOP，见 `sessions`）。
public enum AdoptionJudge {

    private typealias A = ActionConstants.Adoption

    // MARK: - 窗口

    /// 日动作的采纳窗口；E 与没投放的决定（`!isIssued`，如 12:00 后才决定的 A）为 nil。钟点按 `calendar` 里决定所在的当地日，
    /// 跨夏令时按当地钟点（与字幕时窗同一算法，不是「零点 + n 小时」）。
    public static func window(for decision: DailyActionDecision, calendar: Calendar) -> AdoptionWindow? {
        guard decision.isIssued else { return nil }
        switch decision.action {
        case .walk:
            let stepsEnd = ActionSubtitle.localTime(
                hour: A.walkStepsWindowEndHour, daysAfter: 0, of: decision.decidedAt, calendar: calendar
            )
            return .closesAt(stepsEnd.addingTimeInterval(A.closingGraceSeconds))
        case .easyDay:
            return .closesAt(nextLocalMidnight(after: decision.decidedAt, calendar: calendar).addingTimeInterval(A.closingGraceSeconds))
        case .bedtime, .extraSleep:
            return .nextMainSleep
        case .hold, .weeklyAerobic:
            return nil
        }
    }

    /// W 的采纳窗口：送达 + 7 天；本周不给 W 为 nil。周报是否真的送出由调用方看（只判送出了的 W）。
    public static func window(for decision: WeeklyActionDecision) -> AdoptionWindow? {
        guard decision.action == .weeklyAerobic else { return nil }
        return .closesAt(weeklyInterval(deliverAt: decision.deliverAt).end)
    }

    /// W 的判定区间 [deliverAt, deliverAt + 7 天)（`weeklyAerobic` 的 `window`）。按秒算 7 × 86,400，与 `WeeklyActionSelector`
    /// 的 28 天同一算术。
    public static func weeklyInterval(deliverAt: Date) -> DateInterval {
        DateInterval(start: deliverAt, duration: TimeInterval(A.weeklyWindowDays) * 86_400)
    }

    // MARK: - 判据

    /// A（`actions-v1`，规格 8.2 A、载体表；只判 1.1.0 的旧决定）：会话里已采纳的走动段分钟 ≥ N，或 12:00–20:00 步数 ≥ 前一日同时段 + 100 × N，任一成立即采纳。
    /// - adoptedWalkMinutes：决定当地日读书会话里 `walkAdopted == true` 的走动段分钟之和；没有会话为 0，非有限按 0。
    /// - stepsWindowToday / stepsWindowYesterday：决定当地日与前一日 12:00–20:00 的 Apple 步数；读不到为 nil。
    /// 会话那条不成立而步数那条判不出时，「或」的一边未知 → `unassessable`（不是 `notAdopted`）。
    public static func walk(
        minutes n: Int, adoptedWalkMinutes: Double, stepsWindowToday: Double?, stepsWindowYesterday: Double?
    ) -> AdoptionOutcome {
        if adoptedWalkMinutes.isFinite, adoptedWalkMinutes >= Double(n) { return .adopted }
        guard let today = stepsWindowToday, let yesterday = stepsWindowYesterday, today.isFinite, yesterday.isFinite else {
            return .unassessable
        }
        return today >= yesterday + A.walkStepsPerMinute * Double(n) ? .adopted : .notAdopted
    }

    /// A（`actions-v2`，阶段 7 Task 27）：会话那条同上；否则 12:00–20:00 步数 ≥ 个人基线（`walkStepsBaseline`）+ 0.8 × 100 × N。
    /// 今天的步数或基线缺 → `unassessable`。
    public static func walk(
        minutes n: Int, adoptedWalkMinutes: Double, stepsWindowToday: Double?, stepsBaseline: Double?
    ) -> AdoptionOutcome {
        if adoptedWalkMinutes.isFinite, adoptedWalkMinutes >= Double(n) { return .adopted }
        guard let today = stepsWindowToday, let baseline = stepsBaseline, today.isFinite, baseline.isFinite else {
            return .unassessable
        }
        return today >= walkStepsRequired(minutes: n, baseline: baseline) ? .adopted : .notAdopted
    }

    /// A 的个人基线：决定当地日之前 28 天同一时段的步数（调用方已去掉 TRAVEL 日；读不到或没有样本的天给 nil）的中位，
    /// 有数据的天 < 14 为 nil。
    public static func walkStepsBaseline(_ windows: [Double?]) -> Double? {
        let values = windows.compactMap { $0 }.filter(\.isFinite)
        guard values.count >= A.walkBaselineMinimumDays else { return nil }
        return DeterministicStats.median(values)
    }

    /// A 的门槛：基线 + 0.8 × 100 × N。
    static func walkStepsRequired(minutes n: Int, baseline: Double) -> Double {
        baseline + A.walkBaselineFraction * A.walkStepsPerMinute * Double(n)
    }

    /// B（规格 8.2 B）：次夜入睡的当地钟点（按那一夜自己的偏移；TRAVEL 时 X 本来就是目的地钟点）相对 X 的环形带符号差 < 15 分钟。
    /// - nextNight：周期 t + 1 的主睡眠（决定日当晚那一夜）；没有 → `unassessable`。
    public static func bedtime(targetMinuteOfDay x: Int, nextNight: SleepNight?) -> AdoptionOutcome {
        guard let nextNight else { return .unassessable }
        let late = CircularMinutes.signedDifference(nextNight.localOnsetMinute, from: x)
        return late < A.bedtimeToleranceMinutes ? .adopted : .notAdopted
    }

    /// C（`actions-v2`，阶段 7 Task 27）：次夜入睡（当地钟点）相对「钟点 + M/2」（= 60 日环形中位 − M/2）的环形带符号差 < 15 分钟。
    /// - bedtimeMinuteOfDay：决定时的 C 钟点（`ActionParameters.extraSleepBedtimeMinuteOfDay`）；nil 或次夜无主睡眠 → `unassessable`。
    public static func extraSleep(minutes m: Int, bedtimeMinuteOfDay: Int?, nextNight: SleepNight?) -> AdoptionOutcome {
        guard let clock = bedtimeMinuteOfDay, let nextNight else { return .unassessable }
        let late = CircularMinutes.signedDifference(nextNight.localOnsetMinute, from: extraSleepTarget(bedtime: clock, minutes: m))
        return late < A.extraSleepToleranceMinutes ? .adopted : .notAdopted
    }

    /// C 的判据钟点：钟点 + M/2（模 1440；M 是 10 的倍数，M/2 是整分钟）。
    static func extraSleepTarget(bedtime clock: Int, minutes m: Int) -> Int {
        CircularMinutes.normalized(clock + Int((A.extraSleepBedtimeFraction * Double(m)).rounded()))
    }

    /// C（`actions-v1`，规格 8.2 C；只判 1.1.0 的旧决定）：次夜 TST ≥ 昨夜 TST + 0.6 × M 分钟。
    /// - lastNight：决定所依据的那一夜（周期 t 的主睡眠）；nextNight：周期 t + 1 的主睡眠。任一 TST 缺或非有限 → `unassessable`。
    public static func extraSleep(minutes m: Int, lastNight: SleepNight, nextNight: SleepNight?) -> AdoptionOutcome {
        guard let before = lastNight.totalSleepTime, let after = nextNight?.totalSleepTime, before.isFinite, after.isFinite else {
            return .unassessable
        }
        let extra = A.extraSleepFraction * Double(m) * ActionConstants.secondsPerMinute
        return after >= before + extra ? .adopted : .notAdopted
    }

    /// D（规格 8.2 D）：当日无锻炼 → 采纳（规格原文「无任何锻炼记录视为采纳」）；有锻炼时看各次训练**合计**的区间：
    /// zone 1–2 占比 ≥ 70% 且 zone 4–5 < 5 分钟。有训练缺区间时：已知的 zone 4–5 已 ≥ 5 分钟 → 未采纳（缺的只会让它更多），
    /// 否则 → `unassessable`（附录 B 第 3 条：Xcode 27 前 Apple 锻炼没有区间，没有 WHOOP 同一次时判不出）。
    /// - workouts：决定当地日开始的锻炼，Apple 与 WHOOP 两个来源都给；读不到（HealthKit 锁屏、当天的 WHOOP 锻炼还没拉取）为 nil——
    ///   「读不到」不是「没有锻炼」。
    public static func easyDay(workouts: [WorkoutRecord]?) -> AdoptionOutcome {
        guard let workouts else { return .unassessable }
        let sessions = sessions(workouts)
        guard !sessions.isEmpty else { return .adopted }
        var low: TimeInterval = 0
        var high: TimeInterval = 0
        var total: TimeInterval = 0
        var missing = false
        for session in sessions {
            guard session.hasZoneData else {
                missing = true
                continue
            }
            low += seconds(session.zoneDurations, in: A.easyDayLowZones)
            high += seconds(session.zoneDurations, in: A.easyDayHighZones)
            total += session.zoneDurations.reduce(0, +)
        }
        if high >= A.easyDayMaximumHighSeconds { return .notAdopted }
        guard !missing, total > 0 else { return .unassessable }
        return low / total >= A.easyDayMinimumLowFraction ? .adopted : .notAdopted
    }

    /// W（规格 8.2 W）：窗内 ≥ 1 次户外有氧（走 / 跑 / 徒步 ≥ 20 分钟；区间在时 zone 4–5 ≥ 15 分钟）**且** 窗内 ≥ 1 个合格 VO2 max
    /// 样本（规格「同时产生 VO2 max 观测」；「户外」由这个样本兜住，Apple Watch 只在户外走 / 跑 / 徒步后估 VO2 max）。
    /// - workouts：窗内（按训练开始时刻）的锻炼，两个来源都给；vo2SampleDates：合格 VO2 max 样本的时刻（合格口径同
    ///   `AgeInputsBuilder.qualifiedVO2Samples`）。任一读不到为 nil → `unassessable`。
    /// - window：`weeklyInterval(deliverAt:)`，半开。
    public static func weeklyAerobic(workouts: [WorkoutRecord]?, vo2SampleDates: [Date]?, window: DateInterval) -> AdoptionOutcome {
        guard let workouts, let vo2SampleDates else { return .unassessable }
        func inWindow(_ date: Date) -> Bool {
            date >= window.start && date < window.end
        }
        let exercised = sessions(workouts).contains { inWindow($0.start) && isOutdoorAerobic($0) }
        let observed = vo2SampleDates.contains(where: inWindow)
        return exercised && observed ? .adopted : .notAdopted
    }

    // MARK: - 锻炼合成

    /// 按规格 4.2 把锻炼合成「一次训练」一条：同一次训练的 Apple 与 WHOOP 两条（重叠 ≥ 50% 且起始差 ≤ 10 分钟）合成一条
    ///（`WorkoutDeduplicator.merge`：时段与种类取 Apple 的）。区间取 Apple 的；Apple 的区间不可用时回退同一次训练的 WHOOP
    /// `zone_durations`（规格 8.2 D「无 Apple 锻炼时回退 WHOOP zone_durations」；`merge` 有意把这一步留给动作引擎）。
    /// 不可用的区间（空、含负数或非有限、总和为 0）记为空数组（`hasZoneData == false`）。
    /// 先按 (start, end, id) 排序、同 id 取数组里最后一条，`merge` 的先到先得因此与给入顺序无关；结果也按全序排好（求和顺序固定）。
    static func sessions(_ workouts: [WorkoutRecord]) -> [MergedWorkout] {
        var byID: [String: WorkoutRecord] = [:]
        for workout in workouts {
            byID[workout.workoutID.rawValue] = workout
        }
        let sorted = byID.values.sorted {
            ($0.start, $0.end, $0.workoutID.rawValue) < ($1.start, $1.end, $1.workoutID.rawValue)
        }
        let merged = WorkoutDeduplicator.merge(
            apple: sorted.filter { $0.source == .appleWatch }, whoop: sorted.filter { $0.source == .whoop }
        )
        return merged
            .map { session in
                let whoopZones = session.whoopID.flatMap { byID[$0.rawValue]?.zoneDurations }
                let zones = usableZones(session.zoneDurations) ?? whoopZones.flatMap(usableZones) ?? []
                return MergedWorkout(
                    start: session.start, end: session.end, sport: session.sport, strain: session.strain, zoneDurations: zones,
                    appleID: session.appleID, whoopID: session.whoopID
                )
            }
            .sorted {
                ($0.start, $0.end, $0.appleID?.rawValue ?? "", $0.whoopID?.rawValue ?? "")
                    < ($1.start, $1.end, $1.appleID?.rawValue ?? "", $1.whoopID?.rawValue ?? "")
            }
    }

    /// 可用的区间：非空、各项有限且 ≥ 0、总和 > 0；否则 nil。
    static func usableZones(_ zones: [TimeInterval]) -> [TimeInterval]? {
        guard !zones.isEmpty, zones.allSatisfy({ $0.isFinite && $0 >= 0 }), zones.reduce(0, +) > 0 else { return nil }
        return zones
    }

    /// 区间下标 `indices` 的秒数之和（下标不存在记 0，与 `WorkoutRecord.duration(inZone:)` 同一口径）。
    static func seconds(_ zones: [TimeInterval], in indices: [Int]) -> TimeInterval {
        indices.reduce(0) { zones.indices.contains($1) ? $0 + zones[$1] : $0 }
    }

    /// W 的「符合条件的锻炼」：种类是走 / 跑 / 徒步、时长 ≥ 20 分钟；区间在时 zone 4–5 ≥ 15 分钟。
    static func isOutdoorAerobic(_ session: MergedWorkout) -> Bool {
        guard let sport = session.sport?.lowercased(), A.weeklySports.contains(sport) else { return false }
        let minimum = A.weeklyMinimumWorkoutMinutes * ActionConstants.secondsPerMinute
        guard session.end.timeIntervalSince(session.start) >= minimum else { return false }
        guard session.hasZoneData else { return true }
        return seconds(session.zoneDurations, in: A.weeklyHighZones) >= A.weeklyMinimumHighZoneMinutes * ActionConstants.secondsPerMinute
    }

    /// `date` 所在当地日的次日零点（按当地日历；零点不存在的时区取当天最早时刻，算不出时退回「零点 + 86,400 秒」）。
    private static func nextLocalMidnight(after date: Date, calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: date)
        guard let next = calendar.date(byAdding: .day, value: 1, to: start) else { return start.addingTimeInterval(86_400) }
        return calendar.startOfDay(for: next)
    }
}
