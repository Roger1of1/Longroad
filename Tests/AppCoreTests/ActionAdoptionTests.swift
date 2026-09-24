import ActionEngine
import Foundation
import Ingestion
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 采纳落事件（阶段 4b Task 16 规则 A；判据 = Task 15 的 `AdoptionJudge`）与顺延（裁定 R-A19）。内存库 + 假外部量，串行。
@Suite("动作服务：采纳（阶段 4b Task 16）", .serialized)
struct ActionAdoptionTests {

    /// 先写第 0…`first − 1` 天，再从第 `first` 天起逐日推进：写当天（开放周期）、闭合前一天、拨到当天 07:30、结算后调服务。
    private func simulate(
        _ harness: ActionHarness, from first: Int, through last: Int, configure: @escaping (Int, inout ActionFixtures.Day) -> Void
    ) async throws {
        try await ActionFixtures.seed(harness.store, days: 0...(first - 1), configure: configure)
        for day in first...last {
            try await advance(harness, to: day, configure: configure)
        }
    }

    private func advance(
        _ harness: ActionHarness, to day: Int, configure: (Int, inout ActionFixtures.Day) -> Void
    ) async throws {
        var draft = ActionFixtures.Day()
        configure(day, &draft)
        try await ActionFixtures.seedDay(harness.store, day: day, dayIndex: day, draft: draft, isLast: true)
        var previous = ActionFixtures.Day()
        configure(day - 1, &previous)
        try await ActionFixtures.closeCycle(harness.store, day: day - 1, draft: previous)
        harness.clock.set(Fixture.at(day: day, hour: draft.settledHour))
        await harness.service.afterSettlement()
    }

    /// 第 45 天 C（欠 60 分钟）、第 46 天 A（前两天 4,400 步，触发 2）、第 47 天 D（SWC 带下）、之后平常日。
    private static func scenario(_ day: Int, _ draft: inout ActionFixtures.Day) {
        if day == 45 { draft.need = 8 * 3_600 }
        if [44, 45].contains(day) { draft.steps = 4_400 }
        if day == 47 { draft.band = .below }
    }

    @Test("采纳：窗口已关的决定各落恰好一条 actionAdoption；重跑不重复；E 不落；证据是判据实际用到的量")
    func closedWindowsRecordExactlyOneAdoptionEach() async throws {
        let harness = try ActionHarness()
        try await simulate(harness, from: 45, through: 49, configure: Self.scenario)

        let decisions = try await ActionFixtures.decisions(harness.store)
        #expect(decisions.map(\.action) == [.extraSleep, .walk, .easyDay, .hold, .hold])
        let adoptions = try await ActionFixtures.adoptions(harness.store)
        #expect(adoptions.map(\.cycleID) == ["c45", "c46", "c47"], "E（第 48、49 天）不落")
        #expect(adoptions.allSatisfy { $0.weekIndex == nil })

        // C：下一个主睡眠（第 46 天那一夜，TST 7 h）出现后判——没多睡（+0 < 0.6 × 60）。
        let extraSleep = adoptions[0]
        #expect(extraSleep.action == .extraSleep && extraSleep.outcome == .notAdopted)
        #expect(extraSleep.evaluatedAt == Fixture.at(day: 46, hour: 7.5))
        #expect(extraSleep.evidence == [
            "extraSleepMinutes": 60, "requiredGainMinutes": 36, "lastNightSleepMinutes": 420, "nextNightSleepMinutes": 420,
            "gainedMinutes": 0,
        ])
        // A：第 46 天 22:00 窗口关，第 47 天清晨判——没有会话，12:00–20:00 步数 3,000 对 3,000（要 + 2,500）。
        let walk = adoptions[1]
        #expect(walk.action == .walk && walk.outcome == .notAdopted)
        #expect(walk.evaluatedAt == Fixture.at(day: 47, hour: 7.5))
        #expect(walk.evidence == [
            "walkMinutes": 25, "adoptedWalkMinutes": 0, "stepsToday": 3_000, "stepsYesterday": 3_000, "stepsRequired": 5_500,
        ])
        // D：第 48 天 02:00 窗口关，第 48 天清晨判——当天没有锻炼 → 采纳。锻炼只查决定当地日。
        let easy = adoptions[2]
        #expect(easy.action == .easyDay && easy.outcome == .adopted)
        #expect(easy.evidence == ["sessions": 0, "zonedSessions": 0, "highZoneSeconds": 0])
        #expect(harness.fakes.workoutCalls.contains(DateInterval(start: Fixture.at(day: 47, hour: 0), end: Fixture.at(day: 48, hour: 0))))

        // 事件的周期号挂决定所属周期。
        let events = try await harness.store.events(kind: AppCoreConstants.Action.adoptionEventKind)
        #expect(events.map(\.cycleID) == ["c45", "c46", "c47"])

        // 重跑不重复。
        harness.clock.advance(by: 3_600)
        await harness.service.afterSettlement()
        await harness.service.afterSettlement()
        #expect(try await ActionFixtures.adoptions(harness.store).count == 3)
    }

    @Test("采纳窗口未关不判：A 当天 22:00 前、B / C 下一行还没结算")
    func openWindowsWait() async throws {
        let harness = try ActionHarness()
        try await simulate(harness, from: 45, through: 46, configure: Self.scenario)
        // 第 46 天 21:00 再跑：A（第 46 天）的窗口 22:00 才关。
        harness.clock.set(Fixture.at(day: 46, hour: 21))
        await harness.service.afterSettlement()
        #expect(try await ActionFixtures.adoptions(harness.store).map(\.cycleID) == ["c45"])
        harness.clock.set(Fixture.at(day: 46, hour: 22))
        await harness.service.afterSettlement()
        #expect(try await ActionFixtures.adoptions(harness.store).map(\.cycleID) == ["c45", "c46"], "恰在 22:00 可判")
    }

    // MARK: - 顺延（裁定 R-A19）

    @Test("HealthKit 读失败绝不产生「已采纳」的 D：窗口已关也顺延不落；72 小时后仍读不到落 unassessable 并记原因")
    func workoutReadFailureNeverAdoptsEasyDay() async throws {
        let harness = try ActionHarness()
        harness.fakes.setWorkoutError(FakeFailure(message: "protectedDataUnavailable"))
        try await simulate(harness, from: 47, through: 50, configure: Self.scenario)
        // 第 48、49、50 天清晨都读不到：窗口第 48 天 02:00 关，上限到第 51 天 02:00。
        #expect(try await ActionFixtures.adoptions(harness.store).isEmpty, "读不到 ≠ 没有锻炼：不落、不判采纳")

        try await advance(harness, to: 51, configure: Self.scenario)
        let adoptions = try await ActionFixtures.adoptions(harness.store)
        #expect(adoptions.count == 1)
        let easy = try #require(adoptions.first)
        #expect(easy.cycleID == "c47" && easy.action == .easyDay)
        #expect(easy.outcome == .unassessable)
        #expect(easy.evidence == [ActionAdoptionAttempt.readFailedKey: 1, ActionAdoptionAttempt.deferralExpiredKey: 1])
        #expect(!adoptions.contains { $0.outcome == .adopted })
    }

    @Test("顺延之后读得到了：按真实锻炼判（有高强度训练 → 未采纳），不是「无锻炼 → 采纳」")
    func deferredEasyDayIsJudgedOnRealWorkoutsOnceReadable() async throws {
        let harness = try ActionHarness()
        harness.fakes.setWorkoutError(FakeFailure(message: "locked"))
        // 第 47 天 18:00 一次 WHOOP 记录的间歇跑：zone 4–5 共 10 分钟。
        harness.fakes.setWorkouts([WorkoutRecord(
            workoutID: WorkoutID("whoop:w1"), start: Fixture.at(day: 47, hour: 18), end: Fixture.at(day: 47, hour: 18.75),
            sport: "running", strain: 12, zoneDurations: [0, 600, 900, 600, 400, 200], source: .whoop
        )])
        try await simulate(harness, from: 47, through: 48, configure: Self.scenario)
        #expect(try await ActionFixtures.adoptions(harness.store).isEmpty)

        harness.fakes.setWorkoutError(nil)
        try await advance(harness, to: 49, configure: Self.scenario)
        let easy = try #require(try await ActionFixtures.adoptions(harness.store).first)
        #expect(easy.outcome == .notAdopted)
        #expect(easy.evidence["highZoneSeconds"] == 600 && easy.evidence["sessions"] == 1 && easy.evidence["zonedSessions"] == 1)
        #expect(easy.evidence[ActionAdoptionAttempt.deferralExpiredKey] == nil)
    }

    @Test("C：次夜已结算但仍是临时结算、TST 还没打分 → 顺延；打分后按真实 TST 判")
    func extraSleepWaitsForScoredNextNight() async throws {
        let harness = try ActionHarness()
        try await simulate(harness, from: 45, through: 45, configure: Self.scenario)
        // 第 46 天临时结算：当晚的主睡眠在库里、还没打分。
        try await advance(harness, to: 46) { day, draft in
            Self.scenario(day, &draft)
            if day == 46 {
                draft.isProvisional = true
                draft.tst = nil
            }
        }
        #expect(try await ActionFixtures.adoptions(harness.store).isEmpty)

        // 同一周期 10:00 转正式：TST 7 h 50 min（多睡 50 分钟 ≥ 36）。
        try await advance(harness, to: 46) { day, draft in
            Self.scenario(day, &draft)
            if day == 46 {
                draft.tst = 7 * 3_600 + 50 * 60
                draft.revision = 60
                draft.settledHour = 10
            }
        }
        let adoption = try #require(try await ActionFixtures.adoptions(harness.store).first)
        #expect(adoption.cycleID == "c45" && adoption.outcome == .adopted)
        #expect(adoption.evidence["gainedMinutes"] == 50)
    }

    // MARK: - W

    @Test("W 采纳：送出的 W 周报过 7 天后落一条 actionAdoption（挂最新结算周期）；重跑不重复")
    func weeklyAdoptionAfterSevenDays() async throws {
        let harness = try ActionHarness()
        try await ActionFixtures.seed(harness.store, days: 0...10)
        let deliverAt = Fixture.at(day: 3, hour: 20)
        let week = WeekIndex.index(of: deliverAt, calendar: Fixture.calendar)
        let record = NotificationRecord(
            id: WeeklyDigestPolicy.id(weekIndex: week), kind: .weekly, cycleID: nil, dayIndex: nil, deliverAt: deliverAt, channel: .push,
            facts: NotificationFacts(
                layer: .behavior, featureKey: nil, worsening: nil, consecutiveNights: nil, windowWeeks: nil, cause: nil,
                action: "本周补一次户外有氧", actionID: "W"
            )
        )
        try await harness.store.appendEvent(
            cycleID: "", kind: AppCoreConstants.Notification.sentEventKind, detail: try CanonicalJSON.encode(record), at: deliverAt
        )
        // 窗内：第 5 天户外跑 25 分钟（Apple，区间不可用）+ 同日一个合格 VO2 max 样本；窗外的样本不算。
        harness.fakes.setWorkouts([WorkoutRecord(
            workoutID: WorkoutID("apple:run"), start: Fixture.at(day: 5, hour: 7), end: Fixture.at(day: 5, hour: 7).addingTimeInterval(25 * 60),
            sport: "running", strain: nil, zoneDurations: [], source: .appleWatch
        )])
        harness.fakes.setVO2([(Fixture.at(day: 5, hour: 8), 44), (Fixture.at(day: 1, hour: 8), 44)])

        harness.clock.set(Fixture.at(day: 10, hour: 19.9))
        await harness.service.afterSettlement()
        #expect(try await ActionFixtures.adoptions(harness.store).isEmpty, "送达 + 7 天之前不判")

        harness.clock.set(Fixture.at(day: 10, hour: 20))
        await harness.service.afterSettlement()
        let adoptions = try await ActionFixtures.adoptions(harness.store)
        #expect(adoptions.count == 1)
        let weekly = try #require(adoptions.first)
        #expect(weekly.action == .weeklyAerobic && weekly.weekIndex == week && weekly.cycleID == nil)
        #expect(weekly.outcome == .adopted)
        #expect(weekly.evidence == ["sessions": 1, "qualifyingSessions": 1, "vo2Samples": 1])
        let events = try await harness.store.events(kind: AppCoreConstants.Action.adoptionEventKind)
        #expect(events.first?.cycleID == "c10", "挂最新结算周期")

        harness.clock.advance(by: 86_400)
        await harness.service.afterSettlement()
        #expect(try await ActionFixtures.adoptions(harness.store).count == 1)
    }
}
