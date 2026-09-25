import Foundation
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures
private typealias S = SelectionFixtures

@Suite("采纳判据（规格 8.2 采纳信号列与载体表；Task 15 规则 A）")
struct AdoptionJudgeTests {

    /// 一次锻炼：从 `start` 起 `minutes` 分钟；id 带来源前缀（与生产的 "apple:" / "whoop:" 同形）。
    static func workout(
        _ id: String,
        _ source: WorkoutSource = .whoop,
        start: Date = S.at(S.t, 18),
        minutes: Double = 40,
        sport: String? = "running",
        zones: [TimeInterval] = []
    ) -> WorkoutRecord {
        WorkoutRecord(
            workoutID: WorkoutID("\(source.rawValue):\(id)"), start: start, end: start.addingTimeInterval(minutes * 60),
            sport: sport, strain: 8, zoneDurations: zones, source: source
        )
    }

    static func walk(_ n: Int, _ session: Double, _ today: Double?, _ yesterday: Double?) -> AdoptionOutcome {
        AdoptionJudge.walk(minutes: n, adoptedWalkMinutes: session, stepsWindowToday: today, stepsWindowYesterday: yesterday)
    }

    @Test("A：会话日已采纳走动分钟 ≥ N → adopted；不足但 12:00–20:00 步数达标 → adopted")
    func walkAdopted() {
        // 会话里已采纳的走动段累计 ≥ N：步数可缺、也可比昨天少。
        #expect(Self.walk(25, 25, nil, nil) == .adopted)
        #expect(Self.walk(25, 30, 1_000, 9_000) == .adopted)
        // 会话不够（20 < 25），12:00–20:00 步数 ≥ 前一日同时段 + 100 × 25：恰好 +2,500 算（≥），差一步不算。
        #expect(Self.walk(25, 20, 6_500, 4_000) == .adopted)
        #expect(Self.walk(25, 20, 6_499, 4_000) == .notAdopted)
        // 无会话（0 分钟）、两段步数都在：按步数判。
        #expect(Self.walk(15, 0, 5_500, 4_000) == .adopted)
        #expect(Self.walk(15, 0, 5_000, 4_000) == .notAdopted)
        // 会话分钟非有限按没有会话处理，照样看步数。
        #expect(Self.walk(15, .nan, 5_500, 4_000) == .adopted)
    }

    @Test("A：无会话且步数缺 → unassessable")
    func walkUnassessable() {
        #expect(Self.walk(25, 0, nil, 4_000) == .unassessable)
        #expect(Self.walk(25, 0, 6_500, nil) == .unassessable)
        #expect(Self.walk(25, 0, .nan, 4_000) == .unassessable)
        // 会话有但不够、步数缺：两条判据是「或」，会话那条不成立而步数那条判不出——不是 notAdopted。
        #expect(Self.walk(25, 10, nil, nil) == .unassessable)
    }

    @Test("B：次夜入睡早于 X + 15 分钟（X = 00:00 时 23:50 算早、00:20 算晚）")
    func bedtime() {
        func night(_ onset: Int, offset: TimeInterval = F.offset) -> SleepNight {
            F.night(day: S.t + 1, onset: onset, offset: offset)
        }
        // X = 00:00：23:50 入睡的环形差是 −10（跨午夜不按 1,430 算），00:20 是 +20。
        #expect(AdoptionJudge.bedtime(targetMinuteOfDay: 0, nextNight: night(23 * 60 + 50)) == .adopted)
        #expect(AdoptionJudge.bedtime(targetMinuteOfDay: 0, nextNight: night(20)) == .notAdopted)
        // 「早于 X + 15」是严格的：+14 算、+15 不算。
        #expect(AdoptionJudge.bedtime(targetMinuteOfDay: 0, nextNight: night(14)) == .adopted)
        #expect(AdoptionJudge.bedtime(targetMinuteOfDay: 0, nextNight: night(15)) == .notAdopted)
        // X = 23:00：22:30、23:10 算早，23:30 算晚。
        #expect(AdoptionJudge.bedtime(targetMinuteOfDay: 23 * 60, nextNight: night(22 * 60 + 30)) == .adopted)
        #expect(AdoptionJudge.bedtime(targetMinuteOfDay: 23 * 60, nextNight: night(23 * 60 + 10)) == .adopted)
        #expect(AdoptionJudge.bedtime(targetMinuteOfDay: 23 * 60, nextNight: night(23 * 60 + 30)) == .notAdopted)
        // 次夜按那一夜自己的偏移取当地钟点（TRAVEL 时 X 本来就是目的地钟点）：+09:00 的 00:05。
        #expect(AdoptionJudge.bedtime(targetMinuteOfDay: 0, nextNight: night(5, offset: 9 * 3_600)) == .adopted)
        // 次夜没有主睡眠 → 不可判。
        #expect(AdoptionJudge.bedtime(targetMinuteOfDay: 0, nextNight: nil) == .unassessable)
    }

    @Test("C：次夜 TST ≥ 昨夜 + 0.6 M；次夜无记录时窗口未关")
    func extraSleep() throws {
        let days = S.with([.sleepDebt])
        let decision = S.decide(days)
        let lastNight = try #require(days.last?.lastNight)
        let m = try #require(decision.parameters.extraSleepMinutes)
        // 夹具：睡 6 h 40 min、需求 7 h 30 min → M = 50；门槛 = 6 h 40 min + 0.6 × 50 min = 7 h 10 min。
        #expect(decision.action == .extraSleep && m == 50)
        func next(_ tst: TimeInterval?) -> SleepNight { F.night(day: S.t + 1, onset: 23 * 60, tst: tst) }
        let threshold = F.duration(hours: 7, minutes: 10)
        #expect(AdoptionJudge.extraSleep(minutes: m, lastNight: lastNight, nextNight: next(threshold)) == .adopted)
        #expect(AdoptionJudge.extraSleep(minutes: m, lastNight: lastNight, nextNight: next(threshold - 1)) == .notAdopted)
        #expect(AdoptionJudge.extraSleep(minutes: m, lastNight: lastNight, nextNight: next(F.duration(hours: 8))) == .adopted)
        // 任一 TST 缺 → 不可判。
        #expect(AdoptionJudge.extraSleep(minutes: m, lastNight: lastNight, nextNight: next(nil)) == .unassessable)
        let unscored = F.night(day: S.t, onset: 23 * 60, tst: nil)
        #expect(AdoptionJudge.extraSleep(minutes: m, lastNight: unscored, nextNight: next(threshold)) == .unassessable)
        // 次夜还没有记录：窗口是「下一个主睡眠」，没关；硬判也只给 unassessable，不给 notAdopted。
        #expect(AdoptionJudge.window(for: decision, calendar: S.calendar) == .nextMainSleep)
        #expect(AdoptionJudge.extraSleep(minutes: m, lastNight: lastNight, nextNight: nil) == .unassessable)
    }

    @Test("D：无锻炼 → adopted；占比 0.75 且 zone 4–5 200 s → adopted；有锻炼缺区间 → unassessable")
    func easyDay() {
        // 规格原文「无任何锻炼记录视为采纳」；读不到当天的锻炼（HealthKit 锁屏、WHOOP 锻炼还没拉）不等于没有锻炼。
        #expect(AdoptionJudge.easyDay(workouts: []) == .adopted)
        #expect(AdoptionJudge.easyDay(workouts: nil) == .unassessable)

        // 单次：zone 1–2 占 1,200 / 1,600 = 0.75，zone 4–5 = 200 s。
        let easy = Self.workout("easy", zones: [100, 600, 600, 100, 150, 50])
        #expect(easy.lowIntensityFraction == 0.75 && easy.highIntensitySeconds == 200)
        #expect(AdoptionJudge.easyDay(workouts: [easy]) == .adopted)
        // 边界：占比恰 0.7 算（≥）；zone 4–5 恰 300 s 不算（< 5 分钟）。
        #expect(AdoptionJudge.easyDay(workouts: [Self.workout("a", zones: [1, 700, 0, 0, 299, 0])]) == .adopted)
        #expect(AdoptionJudge.easyDay(workouts: [Self.workout("b", zones: [0, 700, 0, 0, 300, 0])]) == .notAdopted)
        #expect(AdoptionJudge.easyDay(workouts: [Self.workout("c", zones: [0, 699, 0, 301, 0, 0])]) == .notAdopted)
        // 单次锻炼与 `WorkoutRecord.lowIntensityFraction / highIntensitySeconds`（阶段 1 为 D 写的口径）逐条一致。
        let table: [[TimeInterval]] = [
            [0, 900, 300, 0, 0, 0], [0, 400, 300, 300, 0, 0], [0, 800, 0, 0, 200, 100], [600, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 60],
        ]
        for zones in table {
            let record = Self.workout("t", zones: zones)
            let expected: AdoptionOutcome = record.lowIntensityFraction >= 0.7 && record.highIntensitySeconds < 300
                ? .adopted : .notAdopted
            #expect(AdoptionJudge.easyDay(workouts: [record]) == expected)
        }

        // 当日合计：早上一次单看只有 0.6，晚上一次全在 zone 2，合计 1,200 / 1,600 = 0.75 → 采纳。
        let morning = Self.workout("m", start: S.at(S.t, 7), zones: [100, 600, 0, 100, 150, 50])
        let evening = Self.workout("e", start: S.at(S.t, 18), zones: [0, 0, 600, 0, 0, 0])
        #expect(AdoptionJudge.easyDay(workouts: [morning]) == .notAdopted)
        #expect(AdoptionJudge.easyDay(workouts: [morning, evening]) == .adopted)

        // 缺区间：Apple 锻炼（Xcode 27 前区间为空）且没有 WHOOP 的同一次 → 不可判。
        let appleOnly = Self.workout("apple", .appleWatch, start: S.at(S.t, 18))
        #expect(AdoptionJudge.easyDay(workouts: [appleOnly]) == .unassessable)
        // 同一次训练 Apple 与 WHOOP 各一条（起始差 3 分钟）：合成一次，Apple 没区间时回退 WHOOP 的区间；给入顺序无关。
        let whoopTwin = Self.workout("twin", start: S.at(S.t, 18, 3), minutes: 38, zones: [100, 600, 600, 100, 150, 50])
        #expect(AdoptionJudge.easyDay(workouts: [appleOnly, whoopTwin]) == .adopted)
        #expect(AdoptionJudge.easyDay(workouts: [whoopTwin, appleOnly]) == .adopted)
        // Apple 有区间时用 Apple 的（规格 4.2 / 8.2 D）：Apple 说上了强度，WHOOP 说很轻，以 Apple 为准。
        let appleHard = Self.workout("hard", .appleWatch, start: S.at(S.t, 18), zones: [0, 300, 300, 0, 600, 0])
        #expect(AdoptionJudge.easyDay(workouts: [appleHard, whoopTwin]) == .notAdopted)
        // WHOOP 区间全为 0 等于没有区间。
        #expect(AdoptionJudge.easyDay(workouts: [Self.workout("zero", zones: [0, 0, 0, 0, 0, 0])]) == .unassessable)
        // 另一次已知的 zone 4–5 已 ≥ 300 s：缺区间的那次只会让它更多，判未采纳而不是不可判。
        let knownHard = Self.workout("known", start: S.at(S.t, 7), zones: [0, 600, 0, 0, 400, 0])
        #expect(AdoptionJudge.easyDay(workouts: [appleOnly, knownHard]) == .notAdopted)
        // 已知的都轻、但中午另有一次缺区间：占比判不出 → 不可判。
        let noon = Self.workout("noon", .appleWatch, start: S.at(S.t, 12))
        #expect(AdoptionJudge.easyDay(workouts: [noon, morning, evening]) == .unassessable)
    }

    @Test("W：窗内户外走 25 分钟且有合格样本 → adopted；只有锻炼没有样本 → notAdopted")
    func weeklyAerobic() {
        let deliverAt = S.at(S.t, 20)
        let window = AdoptionJudge.weeklyInterval(deliverAt: deliverAt)
        let twoDaysLater = deliverAt.addingTimeInterval(2 * 86_400)
        let walk = Self.workout("walk", .appleWatch, start: twoDaysLater, minutes: 25, sport: "walking")
        let sample = twoDaysLater.addingTimeInterval(30 * 60)
        func judge(_ workouts: [WorkoutRecord]?, _ samples: [Date]?) -> AdoptionOutcome {
            AdoptionJudge.weeklyAerobic(workouts: workouts, vo2SampleDates: samples, window: window)
        }

        #expect(window.start == deliverAt && window.duration == 7 * 86_400)
        #expect(judge([walk], [sample]) == .adopted)
        #expect(judge([walk], []) == .notAdopted)
        #expect(judge([], [sample]) == .notAdopted)
        // 跑、徒步也算；不到 20 分钟、骑车、窗外的不算。
        #expect(judge([Self.workout("run", .appleWatch, start: twoDaysLater, minutes: 20, sport: "running")], [sample]) == .adopted)
        #expect(judge([Self.workout("hike", .appleWatch, start: twoDaysLater, minutes: 90, sport: "hiking")], [sample]) == .adopted)
        #expect(judge([Self.workout("short", .appleWatch, start: twoDaysLater, minutes: 19, sport: "walking")], [sample]) == .notAdopted)
        #expect(judge([Self.workout("bike", .appleWatch, start: twoDaysLater, minutes: 60, sport: "cycling")], [sample]) == .notAdopted)
        let before = Self.workout("early", .appleWatch, start: deliverAt.addingTimeInterval(-3_600), minutes: 30, sport: "walking")
        #expect(judge([before], [sample]) == .notAdopted)
        // 半开窗：恰在送达 + 7 天的样本属于下一周。
        #expect(judge([walk], [window.end]) == .notAdopted)
        #expect(judge([walk], [window.start]) == .adopted)

        // 区间在时再查「≥ 15 分钟 zone 4 以上」：同一次训练的 WHOOP 区间 zone 4–5 只有 10 分钟 → 不算；15 分钟 → 算。
        let whoopEasy = Self.workout(
            "we", start: twoDaysLater.addingTimeInterval(60), minutes: 25, sport: "walking", zones: [0, 600, 300, 0, 600, 0]
        )
        let whoopHard = Self.workout(
            "wh", start: twoDaysLater.addingTimeInterval(60), minutes: 25, sport: "walking", zones: [0, 300, 0, 300, 600, 300]
        )
        #expect(judge([walk, whoopEasy], [sample]) == .notAdopted)
        #expect(judge([walk, whoopHard], [sample]) == .adopted)

        // HealthKit 读不到（锻炼或 VO2 max 任一）→ 不可判。
        #expect(judge(nil, [sample]) == .unassessable)
        #expect(judge([walk], nil) == .unassessable)
    }

    @Test("上不了屏的决定不算投放（裁定 R-A26 修订）：不进冷却与轮换记录、没有采纳窗口、没有字幕种类；同一条上得了屏时照常")
    func maskedDecisionIsNotDelivered() {
        for decision in [S.decide(S.with([.stepsDrift])), S.decide(S.with([.sleepDebt])), S.decide(S.with([.hrvBelowBand]))] {
            #expect(decision.isIssued && decision.issued != nil && decision.subtitleKind == .action)
            #expect(AdoptionJudge.window(for: decision, calendar: S.calendar) != nil)
            let masked = DailyActionDecision(
                cycleID: decision.cycleID, dayIndex: decision.dayIndex, decidedAt: decision.decidedAt, action: decision.action,
                chosenSource: decision.chosenSource, parameters: decision.parameters, variant: decision.variant,
                consolidatedAfter: decision.consolidatedAfter, legacyText: decision.legacyText, morning: decision.morning, evening: decision.evening,
                evaluation: decision.evaluation, blocked: decision.blocked, deviceInconsistent: decision.deviceInconsistent,
                engineVersion: decision.engineVersion, libraryTag: decision.libraryTag, supersedesDecidedAt: nil, maskedBySystemState: true
            )
            #expect(masked.isMasked && masked.morning == decision.morning && masked.evening == decision.evening, "时窗照旧记着")
            #expect(!masked.isIssued && masked.issued == nil && masked.subtitleKind == nil)
            #expect(AdoptionJudge.window(for: masked, calendar: S.calendar) == nil)
        }
    }

    @Test("窗口关闭时刻：A 20:00 + 2 h、D 24:00 + 2 h、B/C 下一个主睡眠、W 送达 + 7 天、E 无窗口")
    func windows() throws {
        func window(_ decision: DailyActionDecision) -> AdoptionWindow? {
            AdoptionJudge.window(for: decision, calendar: S.calendar)
        }
        let walk = S.decide(S.with([.stepsDrift]))
        let easy = S.decide(S.with([.hrvBelowBand]))
        let bedtime = S.decide(S.with([.lateOnset]))
        let extra = S.decide(S.with([.sleepDebt]))
        let hold = S.decide(S.quiet())
        #expect(walk.action == .walk && easy.action == .easyDay && bedtime.action == .bedtime && extra.action == .extraSleep)
        #expect(hold.action == .hold && hold.text(.zhHans) == nil)

        // 决定在决定日 08:00；A 在当地 22:00、D 在次日当地 02:00 关。
        #expect(window(walk) == .closesAt(S.at(S.t, 22)))
        #expect(window(easy) == .closesAt(S.at(S.t, 26)))
        #expect(window(bedtime) == .nextMainSleep && window(extra) == .nextMainSleep)
        #expect(window(hold) == nil)
        // E 巩固句也不判（规格 8.2 E 的采纳信号是「—」）。
        let history = S.with([.sleepDebt], through: S.t - 1)
        let yesterday = S.decide(history)
        let consolidation = S.decide(
            history + S.quiet(from: S.t, through: S.t), issued: [yesterday].compactMap(\.issued), yesterday: yesterday,
            adoption: .adopted
        )
        #expect(consolidation.action == .hold && consolidation.isIssued && window(consolidation) == nil)
        // 没投放的决定不判：12:00 后才决定的 A 没有字幕时窗。
        let late = S.decide(S.with([.stepsDrift]), decidedAt: S.at(S.t, 13))
        #expect(late.action == .walk && !late.isIssued && window(late) == nil)

        // W：送达 + 7 天；本周不给 W 没有窗口。
        let deliverAt = S.at(S.t, 20)
        func weekly(acute: Bool) -> WeeklyActionDecision {
            WeeklyActionSelector.decide(
                WeeklyActionInputs(
                    weekIndex: 30, deliverAt: deliverAt, daysSinceFirstScored: 200, longTermActive: true,
                    aerobicDeclines: [], lastQualifiedVO2At: nil, acuteActive: acute
                ),
                issued: []
            )
        }
        #expect(weekly(acute: false).action == .weeklyAerobic && weekly(acute: true).action == nil)
        #expect(AdoptionJudge.window(for: weekly(acute: false)) == .closesAt(deliverAt.addingTimeInterval(7 * 86_400)))
        #expect(AdoptionJudge.window(for: weekly(acute: true)) == nil)

        // 夏令时按当地钟点：America/New_York 2026-03-08 只有 23 小时（02:00 跳到 03:00）。
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let decidedAt = Date(timeIntervalSince1970: 1_772_971_200)  // 2026-03-08 08:00 EDT
        func newYorkWindow(_ sources: Set<TriggerSource>) -> AdoptionWindow? {
            AdoptionJudge.window(
                for: ActionSelector.decideDay(S.inputs(S.with(sources), decidedAt: decidedAt, calendar: newYork)),
                calendar: newYork
            )
        }
        // 22:00 EDT = 03-09 02:00Z（「零点 + 22 h」会是 23:00 EDT）；次日 02:00 EDT = 03-09 06:00Z（「零点 + 26 h」会晚一小时）。
        #expect(newYorkWindow([.stepsDrift]) == .closesAt(Date(timeIntervalSince1970: 1_773_021_600)))
        #expect(newYorkWindow([.hrvBelowBand]) == .closesAt(Date(timeIntervalSince1970: 1_773_036_000)))
    }
}
