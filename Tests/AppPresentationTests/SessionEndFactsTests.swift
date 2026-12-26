import FocusSession
import Foundation
import Testing
import VitalsCore
@testable import AppPresentation

/// 专注结束弹层「See the numbers」里的行（Field Notebook 第 3 步、D-UI-10 第 23 条；in the closed row since 25 December 2026, D-UI-28）：读书三行（专注了多久 + 几段、
/// 心率、走动后回落）、运动两行（心率、这一场多长 + 怎么结束），心率的两行只在覆盖够时出，没有它们就没有这一格；回落的说法与成本计算的「不计」规则、分档一致。
/// 纯函数，云端探测包也跑。
@Suite("专注结束的事实行 SessionEndFacts")
struct SessionEndFactsTests {

    private static let start = Date(timeIntervalSince1970: 1_790_000_000)
    private static let id = UUID(uuidString: "F0C05000-0000-4000-8000-0000000000E1") ?? UUID()

    private static func minutes(_ value: Double) -> Date {
        start.addingTimeInterval(value * 60)
    }

    /// 读 25 / 走 5 交替：读 0–25、走 25–30、读 30–55、走 55–60、读 60–85……
    private static func reading(endedAt minute: Double, reason: EndReason = .user, cost: FocusCost?) -> FocusSessionState {
        var state = FocusSessionMachine.start(
            kind: .reading, at: start, statusTier: .steady, rhythm: Rhythm(readingMinutes: 25, walkingMinutes: 5), id: id
        )
        FocusSessionMachine.end(&state, at: minutes(minute), reason: reason)
        state.cost = cost
        return state
    }

    private static func exercise(endedAt minute: Double, reason: EndReason, cost: FocusCost?) -> FocusSessionState {
        var state = FocusSessionMachine.start(
            kind: .exercise, at: start, statusTier: .steady, rhythm: Rhythm(readingMinutes: 25, walkingMinutes: 5), id: id
        )
        FocusSessionMachine.end(&state, at: minutes(minute), reason: reason)
        state.cost = cost
        return state
    }

    private static func cost(
        elevation: Double? = 8.2, recovery: Double? = 3, seated: Int = 95, coverage: Double = 0.9
    ) -> FocusCost {
        FocusCost(elevationBPM: elevation, slopePer10Min: nil, recoveryMinutes: recovery, seatedMinutes: seated, hrCoverage: coverage)
    }

    @Test("读书：三格依次是坐了多久 + 几段、心率、走动后回落；时刻戳是起止")
    func readingHasThreeColumns() throws {
        // 结束在第 105 分钟：读 0–25、30–55、60–85、90–105（截断）= 四段读、三段走完。
        let facts = try #require(SessionEndFacts.make(state: Self.reading(endedAt: 105, cost: Self.cost())))
        #expect(facts.kind == .reading)
        #expect(facts.start == Self.start && facts.end == Self.minutes(105))
        #expect(facts.items == [
            .seated(minutes: 95, stretches: 4),
            .heartRate(deltaBPM: 8, relation: .above),
            .afterWalks(.recovered(minutes: 5, isAtMost: true)),
        ])
        #expect(facts.hasNumbers)
    }

    @Test("没结束、没有成本：没有事实行")
    func needsEndAndCost() {
        let open = FocusSessionMachine.start(
            kind: .reading, at: Self.start, statusTier: .steady, rhythm: Rhythm(readingMinutes: 25, walkingMinutes: 5), id: Self.id
        )
        #expect(SessionEndFacts.make(state: open) == nil)
        #expect(SessionEndFacts.make(state: Self.reading(endedAt: 40, cost: nil)) == nil)
    }

    @Test("心率覆盖不够（< 60%）：只有专注了多久，那是弹层那一句已经说了的，没有「See the numbers」")
    func insufficientCoverageKeepsOnlySeated() throws {
        let facts = try #require(SessionEndFacts.make(state: Self.reading(endedAt: 105, cost: Self.cost(coverage: 0.4))))
        #expect(facts.items == [.seated(minutes: 95, stretches: 4)])
        #expect(!facts.hasNumbers)
        // Under a minute: no sentence on the sheet and no numbers under it, even with a heart rate.
        let atOnce = try #require(SessionEndFacts.make(state: Self.reading(endedAt: 0.3, cost: Self.cost(recovery: nil, seated: 0))))
        #expect(atOnce.items.contains(.heartRate(deltaBPM: 8, relation: .above)) && !atOnce.hasNumbers)
    }

    @Test("心率的说法按引擎分档：≤ +5 都算差不多（负数也是），> +5 是高；数四舍五入")
    func heartRateRelationFollowsEngineBand() throws {
        let table: [(elevation: Double, expected: SessionEndFacts.Item)] = [
            (5, .heartRate(deltaBPM: 5, relation: .about)),
            (5.4, .heartRate(deltaBPM: 5, relation: .above)),
            (-5, .heartRate(deltaBPM: -5, relation: .about)),
            (-7.6, .heartRate(deltaBPM: -8, relation: .about)),
            (0.2, .heartRate(deltaBPM: 0, relation: .about)),
            (22.4, .heartRate(deltaBPM: 22, relation: .above)),
        ]
        for row in table {
            let facts = try #require(SessionEndFacts.make(state: Self.reading(endedAt: 105, cost: Self.cost(elevation: row.elevation))))
            #expect(facts.items.contains(row.expected), "高 \(row.elevation)")
        }
    }

    @Test("走动后回落：没走动段、走动中结束、走完还没回落、快档写 ≤5、一般档四舍五入、慢档写 ≥ 向下取整")
    func afterWalksStatuses() throws {
        func after(_ minute: Double, recovery: Double?) throws -> SessionEndFacts.AfterWalks? {
            let facts = try #require(SessionEndFacts.make(state: Self.reading(endedAt: minute, cost: Self.cost(recovery: recovery))))
            for item in facts.items {
                if case .afterWalks(let value) = item { return value }
            }
            return nil
        }
        #expect(try after(20, recovery: nil) == .noWalkYet, "第一段还没读完")
        #expect(try after(28, recovery: nil) == .walkNotFinished, "第一段走动中结束")
        #expect(try after(30, recovery: nil) == .walkNotFinished, "走动段终点等于结束时刻不算走完（成本计算同一条）")
        #expect(try after(40, recovery: nil) == .tooSoonToTell, "走完了、还没观察到回落")
        #expect(try after(40, recovery: 4.99) == .recovered(minutes: 5, isAtMost: true))
        #expect(try after(40, recovery: 5) == .recovered(minutes: 5, isAtMost: true), "快档的上限含 5")
        #expect(try after(40, recovery: 7.6) == .recovered(minutes: 8, isAtMost: false))
        #expect(try after(40, recovery: 10) == .recovered(minutes: 10, isAtMost: false), "一般档上限含 10，都是实测")
        #expect(try after(80, recovery: 14) == .slow(atLeastMinutes: 14), "慢档可能是下界：写 ≥、不说回到平时")
        #expect(try after(80, recovery: 10.4) == .slow(atLeastMinutes: 10), "慢档向下取整，下界也不写大")
        #expect(try after(80, recovery: 25.7) == .slow(atLeastMinutes: 25), "慢档向下取整")
    }

    @Test("走完以后心率一直没回落：成本计算取下界，事实行写「≥」落得慢，不说回到平时")
    func neverRecoveredIsSlowLowerBound() throws {
        // 读 0–25、走 25–30、读 30–50 结束；HR_base 60、每个桶都是 80（始终高于 60 + 5）。
        // 回落窗 30–50 的最后一个有心率桶起点 45 → 下界 = 45 + 5 − 30 = 20 分钟（> 10 才计）。
        var state = Self.reading(endedAt: 50, cost: nil)
        let buckets = stride(from: 0.0, to: 50, by: 5).map { HeartRateBucket(start: Self.minutes($0), meanHR: 80) }
        state.cost = FocusCostCalculator.cost(session: state, buckets: buckets, baseline: 60, until: Self.minutes(50))
        #expect(state.cost?.recoveryMinutes == 20)
        let facts = try #require(SessionEndFacts.make(state: state))
        #expect(facts.items.contains(.afterWalks(.slow(atLeastMinutes: 20))))
    }

    @Test("段数：结束前开始了的读段；坐了多久照成本给（负数按零）")
    func stretchCount() throws {
        let one = try #require(SessionEndFacts.make(state: Self.reading(endedAt: 10, cost: Self.cost(seated: 10, coverage: 0))))
        #expect(one.items == [.seated(minutes: 10, stretches: 1)])
        let two = try #require(SessionEndFacts.make(state: Self.reading(endedAt: 31, cost: Self.cost(seated: -3, coverage: 0))))
        #expect(two.items == [.seated(minutes: 0, stretches: 2)])
    }

    @Test("运动：心率 + 这一场多长与怎么结束；覆盖不够只有这一场")
    func exerciseHasHeartRateAndSession() throws {
        let auto = try #require(SessionEndFacts.make(state: Self.exercise(endedAt: 48.4, reason: .auto, cost: Self.cost(elevation: 22.2))))
        #expect(auto.kind == .exercise)
        #expect(auto.items == [.heartRate(deltaBPM: 22, relation: .above), .session(minutes: 48, ending: .onItsOwn)])
        #expect(auto.hasNumbers)

        let byYou = try #require(SessionEndFacts.make(state: Self.exercise(endedAt: 30, reason: .user, cost: Self.cost(coverage: 0.2))))
        #expect(byYou.items == [.session(minutes: 30, ending: .byYou)])
        #expect(!byYou.hasNumbers)

        // 兜底：结束时刻钳在 4 小时、原因强制为 timeout。
        let limit = try #require(SessionEndFacts.make(state: Self.exercise(endedAt: 300, reason: .user, cost: Self.cost(coverage: 0))))
        #expect(limit.items == [.session(minutes: 240, ending: .timeLimit)])
        #expect(limit.end == Self.minutes(240))
    }

    @Test("结束原因 → 说法：auto 自己收尾、timeout 到时限、user 与缺失都是本人")
    func endingFromReason() {
        #expect(SessionEndFacts.ending(.auto) == .onItsOwn)
        #expect(SessionEndFacts.ending(.timeout) == .timeLimit)
        #expect(SessionEndFacts.ending(.user) == .byYou)
        #expect(SessionEndFacts.ending(nil) == .byYou)
    }
}
