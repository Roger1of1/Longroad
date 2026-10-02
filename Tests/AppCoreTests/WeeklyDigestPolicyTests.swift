import Foundation
import Ingestion
import ModelEngine
import Testing
@testable import AppCore

/// 周报选题（规格 7.4；阶段 4 Task 12 规则 B）：每周日 20:00 一条、正文就是一条发现；候选 = 上次周报之后的长期层与行为层发现，
/// 4 周作废；设备不一致丢睡眠 RHR 长期发现；56 天内同层同键同方向不重复；收紧级抬门；长期恶化 > 长期好转 > 行为下降 > 周动作，
/// 同类按幅度比降序、并列按 `FeatureKey` 顺序，只选一条。
@Suite("周报选题（规格 7.4）")
struct WeeklyDigestPolicyTests {
    /// day 0（2026-03-01）是星期日；day 7 20:00 是下一个周日的送达时刻。
    static let deliverAt = Fixture.at(day: 7, hour: 20)
    static let weekIndex = WeekIndex.index(of: deliverAt, calendar: Fixture.calendar)
    static let day: TimeInterval = 86_400

    static func candidate(
        _ layer: NotificationLayer, _ key: FeatureKey, worsening: Bool = true, ratio: Double = 1.5,
        probability: Double? = nil, recordedAt: Date = deliverAt.addingTimeInterval(-2 * day), occurredAt: Date? = nil
    ) -> DigestCandidate {
        DigestCandidate(
            layer: layer, featureKey: key.rawValue, worsening: worsening, magnitudeRatio: ratio,
            probability: probability ?? (layer == .behavior ? 0.97 : nil), recordedAt: recordedAt, occurredAt: occurredAt
        )
    }

    static func sentWeekly(_ layer: NotificationLayer, _ key: FeatureKey, worsening: Bool = true, at: Date) -> NotificationRecord {
        NotificationRecord(
            id: "weekly.\(WeekIndex.index(of: at, calendar: Fixture.calendar))", kind: .weekly, cycleID: nil, dayIndex: nil,
            deliverAt: at, channel: .push,
            facts: NotificationFacts(
                layer: layer, featureKey: key.rawValue, worsening: worsening, consecutiveNights: nil, windowWeeks: 8,
                cause: nil, action: nil
            )
        )
    }

    static func select(
        _ candidates: [DigestCandidate], delivered: [NotificationRecord] = [], guards: NotificationGuards = NotificationGuards(),
        since: Date = .distantPast, weeklyAction: WeeklyActionCandidate? = nil
    ) -> NotificationRecord? {
        WeeklyDigestPolicy.select(
            candidates: candidates, delivered: delivered, guards: guards, since: since, weeklyAction: weeklyAction,
            deliverAt: deliverAt, weekIndex: weekIndex
        )
    }

    @Test("下一个周日 20:00（跨夏令时按当地钟点）；周日 20:00 整之后是下一周")
    func nextDeliveryIsSundayEveningLocal() throws {
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        func local(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0, _ second: Int = 0) throws -> Date {
            try #require(newYork.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute, second: second)))
        }

        // 夏令时结束（2026-11-01 02:00）：周三 → 11-01 20:00 EST，比上周日 20:00 EDT 多 1 小时。
        let fallBack = WeeklyDigestPolicy.nextDelivery(after: try local(10, 28, 12), calendar: newYork)
        #expect(fallBack == (try local(11, 1, 20)))
        let components = newYork.dateComponents([.weekday, .hour, .minute], from: fallBack)
        #expect(components.weekday == 1 && components.hour == 20 && components.minute == 0)
        #expect(fallBack.timeIntervalSince(try local(10, 25, 20)) == 7 * Self.day + 3_600)
        // 夏令时开始（2026-03-08 02:00）：周四 → 03-08 20:00 EDT，比上周日少 1 小时。
        let springForward = WeeklyDigestPolicy.nextDelivery(after: try local(3, 5, 9), calendar: newYork)
        #expect(springForward == (try local(3, 8, 20)))
        #expect(springForward.timeIntervalSince(try local(3, 1, 20)) == 7 * Self.day - 3_600)

        // 周日 19:59:59 → 当天 20:00；周日 20:00 整 → 下周日。
        #expect(WeeklyDigestPolicy.nextDelivery(after: try local(11, 1, 19, 59, 59), calendar: newYork) == (try local(11, 1, 20)))
        #expect(WeeklyDigestPolicy.nextDelivery(after: try local(11, 1, 20), calendar: newYork) == (try local(11, 8, 20)))
        // 固定偏移的夹具日历：周一 → 本周日。
        #expect(WeeklyDigestPolicy.nextDelivery(after: Fixture.at(day: 1, hour: 10), calendar: Fixture.calendar) == Self.deliverAt)
        #expect(WeeklyDigestPolicy.id(weekIndex: 123) == "weekly.123")
    }

    @Test("候选：长期层要过 MDC 与 MCID 两道门，幅度比 = |Δ| / MCID；行为层幅度比 = |累计变化| / 实际意义阈，带 P")
    func candidatesFromFindingEvents() {
        let at = Self.deliverAt.addingTimeInterval(-Self.day)
        func longTerm(_ key: FeatureKey, _ change: Double, improving: Bool, mcid: Bool = true) -> EngineFindingEvent {
            EngineFindingEvent(dayIndex: 200, layer: .longTerm, longTerm: LongTermFinding(
                key: key, cumulativeChange: change, credibleInterval: min(change, 0)...max(change, 0), isImprovement: improving,
                exceedsMDC: true, exceedsMCID: mcid, evaluatedAtDay: 200
            ), behavior: nil)
        }
        func behavior(_ key: FeatureKey, _ change: Double, probability: Double) -> EngineFindingEvent {
            EngineFindingEvent(dayIndex: 203, layer: .behavior, longTerm: nil, behavior: BehaviorFinding(
                key: key, slopePerWeek: change / 7, probabilityDeclining: probability, cumulativeChange: change, weeks: 8
            ))
        }
        let candidates = WeeklyDigestPolicy.candidates(findings: [
            (longTerm(.sleepRHR, 3.0, improving: false), at),
            (longTerm(.vo2Max, 2.0, improving: true), at),
            (longTerm(.walkingSpeed, -0.2, improving: false, mcid: false), at),
            (behavior(.steps, -2_100, probability: 0.97), at),
            (behavior(.sleepOnsetShift, 2_700, probability: 0.96), at),
        ])
        #expect(candidates == [
            DigestCandidate(layer: .longTerm, featureKey: "sleepRHR", worsening: true, magnitudeRatio: 1.5, probability: nil, recordedAt: at),
            DigestCandidate(layer: .longTerm, featureKey: "vo2Max", worsening: false, magnitudeRatio: 2.0, probability: nil, recordedAt: at),
            DigestCandidate(layer: .behavior, featureKey: "steps", worsening: true, magnitudeRatio: 2.1, probability: 0.97, recordedAt: at),
            DigestCandidate(layer: .behavior, featureKey: "sleepOnsetShift", worsening: true, magnitudeRatio: 1.5, probability: 0.96, recordedAt: at),
        ])
        // 阶段 7 Task 18：两个心肺通道过了 AD 表（第 34 节 Linux 预览，R-P7-H11）→ 排除集为空，进周报候选；幅度比按各自的 MCID（3 bpm）。
        #expect(AppCoreConstants.Weekly.longTermDigestExcludedKeys.isEmpty)
        #expect(WeeklyDigestPolicy.candidates(findings: [
            (longTerm(.walkingHeartRate, 6, improving: false), at), (longTerm(.heartRateRecovery, -6, improving: false), at),
        ]) == [
            DigestCandidate(layer: .longTerm, featureKey: "walkingHeartRate", worsening: true, magnitudeRatio: 2.0, probability: nil, recordedAt: at),
            DigestCandidate(layer: .longTerm, featureKey: "heartRateRecovery", worsening: true, magnitudeRatio: 2.0, probability: nil, recordedAt: at),
        ])
    }

    @Test("候选的发生时刻取 finding 事件的周期开始（cycleStart）；旧事件没有这个键时退回记录时刻")
    func candidateOccurredAtIsFindingCycleStart() {
        let recordedAt = Self.deliverAt.addingTimeInterval(-Self.day)
        let cycleStart = Self.deliverAt.addingTimeInterval(-40 * Self.day)
        let finding = BehaviorFinding(key: .steps, slopePerWeek: -300, probabilityDeclining: 0.97, cumulativeChange: -2_100, weeks: 8)
        let candidates = WeeklyDigestPolicy.candidates(findings: [
            (EngineFindingEvent(dayIndex: 150, layer: .behavior, longTerm: nil, behavior: finding, cycleStart: cycleStart), recordedAt),
            (EngineFindingEvent(dayIndex: 150, layer: .behavior, longTerm: nil, behavior: finding), recordedAt),
        ])
        #expect(candidates.map(\.occurredAt) == [cycleStart, recordedAt])
        #expect(candidates.map(\.recordedAt) == [recordedAt, recordedAt])
    }

    @Test("优先级：长期恶化 > 长期好转 > 行为下降 > 周动作")
    func priorityAcrossCategories() throws {
        let worsening = Self.candidate(.longTerm, .vo2Max, worsening: true, ratio: 1.1)
        let improving = Self.candidate(.longTerm, .walkingSpeed, worsening: false, ratio: 5)
        let behavior = Self.candidate(.behavior, .steps, ratio: 9)
        let action = WeeklyActionCandidate(actionID: "weekly.walk", variant: 1)

        let first = try #require(Self.select([behavior, improving, worsening], weeklyAction: action))
        #expect(first.facts.featureKey == "vo2Max" && first.facts.worsening == true && first.facts.layer == .longTerm)
        #expect(first.facts.actionVariant == action.variant && first.facts.action == nil, "一件事跟着发现一起出（只记措辞序号）")
        #expect(try #require(Self.select([behavior, improving])).facts.featureKey == "walkingSpeed")
        #expect(try #require(Self.select([behavior])).facts.featureKey == "steps")
        let actionOnly = try #require(Self.select([], weeklyAction: action))
        #expect(actionOnly.facts == NotificationFacts(
            layer: .behavior, featureKey: nil, worsening: nil, consecutiveNights: nil, windowWeeks: nil, cause: nil, action: nil,
            actionID: action.actionID, actionVariant: action.variant
        ))
        #expect(first.facts.actionID == action.actionID, "动作码跟着一件事一起记（阶段 4b Task 16）")
        #expect(Self.select([]) == nil)

        #expect(first.id == "weekly.\(Self.weekIndex)")
        #expect(first.kind == .weekly && first.cycleID == nil && first.dayIndex == nil)
        #expect(first.deliverAt == Self.deliverAt && first.channel == .push)
        #expect(first.facts.windowWeeks == 8 && first.facts.consecutiveNights == nil)
    }

    @Test("同类按幅度比降序，并列按 FeatureKey 顺序")
    func withinCategoryByMagnitudeThenKeyOrder() throws {
        let vo2 = Self.candidate(.longTerm, .vo2Max, ratio: 1.5)
        let rhr = Self.candidate(.longTerm, .sleepRHR, ratio: 2.0)
        #expect(try #require(Self.select([vo2, rhr])).facts.featureKey == "sleepRHR")
        #expect(try #require(Self.select([Self.candidate(.longTerm, .vo2Max, ratio: 2.5), rhr])).facts.featureKey == "vo2Max")
        // 并列：FeatureKey 声明顺序 sleepRHR（1）< vo2Max（5）< walkingSpeed（6），与候选的先后无关。
        let tiedVO2 = Self.candidate(.longTerm, .vo2Max, ratio: 2.0)
        let tiedSpeed = Self.candidate(.longTerm, .walkingSpeed, ratio: 2.0)
        #expect(try #require(Self.select([tiedSpeed, tiedVO2, rhr])).facts.featureKey == "sleepRHR")
        #expect(try #require(Self.select([tiedSpeed, tiedVO2])).facts.featureKey == "vo2Max")
        #expect(try #require(Self.select([Self.candidate(.behavior, .sleepOnsetShift, ratio: 3), Self.candidate(.behavior, .steps, ratio: 3)]))
            .facts.featureKey == "steps")
    }

    @Test("56 天内同层同键同方向不重复；9 周前、反方向、别的层照常")
    func dedupWithinFiftySixDays() throws {
        let rhr = Self.candidate(.longTerm, .sleepRHR, worsening: true, ratio: 2)
        let vo2 = Self.candidate(.longTerm, .vo2Max, worsening: true, ratio: 1.2)
        let eightWeeksAgo = Self.deliverAt.addingTimeInterval(-56 * Self.day)
        let nineWeeksAgo = Self.deliverAt.addingTimeInterval(-63 * Self.day)

        let blocked = try #require(Self.select([rhr, vo2], delivered: [Self.sentWeekly(.longTerm, .sleepRHR, at: eightWeeksAgo)]))
        #expect(blocked.facts.featureKey == "vo2Max", "56 天前送过睡眠 RHR 恶化 → 这次换下一条")
        #expect(try #require(Self.select([rhr, vo2], delivered: [Self.sentWeekly(.longTerm, .sleepRHR, at: nineWeeksAgo)]))
            .facts.featureKey == "sleepRHR")
        #expect(try #require(Self.select([rhr, vo2], delivered: [Self.sentWeekly(.longTerm, .sleepRHR, worsening: false, at: eightWeeksAgo)]))
            .facts.featureKey == "sleepRHR", "反方向不算重复")
        #expect(try #require(Self.select([rhr], delivered: [Self.sentWeekly(.behavior, .sleepRHR, at: eightWeeksAgo)]))
            .facts.featureKey == "sleepRHR", "别的层不算重复")
        #expect(Self.select([rhr], delivered: [Self.sentWeekly(.longTerm, .sleepRHR, at: Self.deliverAt.addingTimeInterval(-7 * Self.day))]) == nil)
        #expect(EngineParameters.Reporting.findingDedupDays == 56)
    }

    @Test("设备不一致时丢睡眠 RHR 长期发现（别的长期发现照常）")
    func deviceInconsistentDropsSleepRHRLongTerm() throws {
        let rhr = Self.candidate(.longTerm, .sleepRHR, worsening: true, ratio: 3)
        let vo2 = Self.candidate(.longTerm, .vo2Max, worsening: false, ratio: 1.2)
        let inconsistent = NotificationGuards(deviceInconsistent: true)
        #expect(try #require(Self.select([rhr, vo2])).facts.featureKey == "sleepRHR")
        #expect(try #require(Self.select([rhr, vo2], guards: inconsistent)).facts.featureKey == "vo2Max")
        #expect(Self.select([rhr], guards: inconsistent) == nil)
    }

    @Test("超过 4 周未送出的候选作废；上次周报之前的发现不算")
    func staleAndAlreadyCoveredCandidatesAreDropped() throws {
        let fresh = Self.candidate(.longTerm, .vo2Max, ratio: 1.2, recordedAt: Self.deliverAt.addingTimeInterval(-27 * Self.day))
        let stale = Self.candidate(.longTerm, .sleepRHR, ratio: 3, recordedAt: Self.deliverAt.addingTimeInterval(-29 * Self.day))
        #expect(try #require(Self.select([stale, fresh])).facts.featureKey == "vo2Max")
        let edge = Self.candidate(.longTerm, .sleepRHR, ratio: 3, recordedAt: Self.deliverAt.addingTimeInterval(-28 * Self.day))
        #expect(try #require(Self.select([edge, fresh])).facts.featureKey == "sleepRHR", "恰好 4 周仍有效")

        let lastWeekly = Self.deliverAt.addingTimeInterval(-7 * Self.day)
        let before = Self.candidate(.longTerm, .sleepRHR, ratio: 3, recordedAt: lastWeekly.addingTimeInterval(-3_600))
        let after = Self.candidate(.longTerm, .vo2Max, ratio: 1.2, recordedAt: lastWeekly.addingTimeInterval(3_600))
        #expect(try #require(Self.select([before, after], since: lastWeekly)).facts.featureKey == "vo2Max")
        #expect(Self.select([before], since: lastWeekly) == nil)
    }

    @Test("4 周作废按发现所在周期的时刻判龄，不按记录时刻：首次回填的全量重放此刻才记下的 5–12 周前的发现不进周报")
    func stalenessIsJudgedByFindingCycleTime() throws {
        let justRecorded = Self.deliverAt.addingTimeInterval(-Self.day)
        // 回填：记录时刻都是一天前，发现所在的周期在 5 周、12 周前 → 作废；27 天前的仍有效。
        let fiveWeeks = Self.candidate(.longTerm, .sleepRHR, ratio: 3, recordedAt: justRecorded,
                                       occurredAt: Self.deliverAt.addingTimeInterval(-35 * Self.day))
        let twelveWeeks = Self.candidate(.behavior, .steps, ratio: 9, recordedAt: justRecorded,
                                         occurredAt: Self.deliverAt.addingTimeInterval(-84 * Self.day))
        let recent = Self.candidate(.longTerm, .vo2Max, ratio: 1.2, recordedAt: justRecorded,
                                    occurredAt: Self.deliverAt.addingTimeInterval(-27 * Self.day))
        #expect(Self.select([fiveWeeks, twelveWeeks]) == nil)
        #expect(try #require(Self.select([fiveWeeks, twelveWeeks, recent])).facts.featureKey == "vo2Max")
        let edge = Self.candidate(.longTerm, .sleepRHR, ratio: 3, recordedAt: justRecorded,
                                  occurredAt: Self.deliverAt.addingTimeInterval(-28 * Self.day))
        #expect(try #require(Self.select([edge, recent])).facts.featureKey == "sleepRHR", "恰好 4 周仍有效")
        // 同窗原因也只看没作废的：12 周前的步数发现不给 4 周内的 VO2 max 当原因。
        #expect(try #require(Self.select([twelveWeeks, recent])).facts.cause == nil)

        // 「上次周报之后」仍按记录时刻：上次周报之前的周期、之后才记下的发现是新的（没进过任何一期周报）。
        let lastWeekly = Self.deliverAt.addingTimeInterval(-7 * Self.day)
        let lateRecorded = Self.candidate(.longTerm, .sleepRHR, ratio: 3, recordedAt: lastWeekly.addingTimeInterval(3_600),
                                          occurredAt: lastWeekly.addingTimeInterval(-3 * Self.day))
        #expect(try #require(Self.select([lateRecorded], since: lastWeekly)).facts.featureKey == "sleepRHR")
    }

    @Test("收紧一级：长期层要求 |Δ| ≥ 1.5 × MCID；行为层要求 P ≥ 0.975；readiness 关掉的层不选")
    func tighteningRaisesDigestGates() throws {
        let longTermOne = NotificationGuards(tightening: [.longTerm: 1])
        #expect(Self.select([Self.candidate(.longTerm, .vo2Max, ratio: 1.49)], guards: longTermOne) == nil)
        #expect(Self.select([Self.candidate(.longTerm, .vo2Max, ratio: 1.5)], guards: longTermOne) != nil)
        #expect(Self.select([Self.candidate(.longTerm, .vo2Max, ratio: 1.99)], guards: NotificationGuards(tightening: [.longTerm: 2])) == nil)

        let behaviorOne = NotificationGuards(tightening: [.behavior: 1])
        #expect(Self.select([Self.candidate(.behavior, .steps, probability: 0.974)], guards: behaviorOne) == nil)
        #expect(Self.select([Self.candidate(.behavior, .steps, probability: 0.975)], guards: behaviorOne) != nil)
        #expect(Self.select([Self.candidate(.behavior, .steps, probability: 0.985)], guards: NotificationGuards(tightening: [.behavior: 2])) == nil)
        #expect(Self.select([Self.candidate(.behavior, .steps, probability: 0.99)], guards: NotificationGuards(tightening: [.behavior: 2])) != nil)
        // 长期层的收紧不碰行为层，反之亦然。
        #expect(Self.select([Self.candidate(.behavior, .steps, probability: 0.96)], guards: longTermOne) != nil)

        let notReady = NotificationGuards(readiness: [.acute, .behavior])
        #expect(try #require(Self.select([Self.candidate(.longTerm, .vo2Max, ratio: 3), Self.candidate(.behavior, .steps)], guards: notReady))
            .facts.layer == .behavior)
    }

    @Test("夜间 HRV 的长期发现（裁定 R-F2）进周报：幅度比 = |Δ| / 0.075；走低与同窗的步数下降方向相符就指名步数；走高不指名；与睡眠 RHR 恶化同类按幅度比排")
    func hrvLongTermFindingReachesDigest() throws {
        let at = Self.deliverAt.addingTimeInterval(-Self.day)
        let event = EngineFindingEvent(dayIndex: 238, layer: .longTerm, longTerm: LongTermFinding(
            key: .lnRMSSD, cumulativeChange: -0.12, credibleInterval: -0.2 ... -0.04, isImprovement: false,
            exceedsMDC: true, exceedsMCID: true, evaluatedAtDay: 238
        ), behavior: nil)
        let candidates = WeeklyDigestPolicy.candidates(findings: [(event, at)])
        let candidate = try #require(candidates.first)
        #expect(candidate.layer == .longTerm && candidate.featureKey == "lnRMSSD" && candidate.worsening)
        #expect(abs(candidate.magnitudeRatio - 0.12 / 0.075) < 1e-12)

        let steps = Self.candidate(.behavior, .steps, ratio: 2)
        let chosen = try #require(Self.select([candidate, steps]))
        #expect(chosen.facts.featureKey == "lnRMSSD" && chosen.facts.worsening == true)
        #expect(chosen.facts.cause == .covariate("steps"))
        let rising = Self.candidate(.longTerm, .lnRMSSD, worsening: false, ratio: 1.6)
        #expect(try #require(Self.select([rising, steps])).facts.cause == nil, "走高与步数下降方向不符")
        // 同类（长期恶化）按幅度比：HRV 1.6 > 睡眠 RHR 1.5。
        let rhr = Self.candidate(.longTerm, .sleepRHR, ratio: 1.5)
        #expect(try #require(Self.select([rhr, candidate])).facts.featureKey == "lnRMSSD")
    }

    @Test("原因：同窗有方向相符的步数行为发现就指名，否则空；发现自己不当自己的原因")
    func covariateCauseNamesMatchingStepsFinding() throws {
        let vo2Down = Self.candidate(.longTerm, .vo2Max, worsening: true, ratio: 1.5)
        let vo2Up = Self.candidate(.longTerm, .vo2Max, worsening: false, ratio: 1.5)
        let steps = Self.candidate(.behavior, .steps, ratio: 2)
        #expect(try #require(Self.select([vo2Down, steps])).facts.cause == .covariate("steps"))
        #expect(try #require(Self.select([vo2Up, steps])).facts.cause == nil, "好转与步数下降方向不符")
        #expect(try #require(Self.select([vo2Down])).facts.cause == nil)
        #expect(try #require(Self.select([steps])).facts.cause == nil)
        let midpoint = Self.candidate(.behavior, .sleepOnsetShift, ratio: 4)
        let chosen = try #require(Self.select([midpoint, steps]))
        #expect(chosen.facts.featureKey == "sleepOnsetShift" && chosen.facts.cause == .covariate("steps"))
    }
}
