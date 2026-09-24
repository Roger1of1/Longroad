import Foundation
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures

@Suite("派生触发的健康期校准（规格 8.1「≤ 1 次 / 30 天，前 60 天回放校准」；R-A13）")
struct TriggerCalibrationTests {

    /// 首个打分日；校准窗 [10, 69]。
    static let first = 10
    static let window = 10...69

    /// 平常日序列：9,000 步（Y < 0）、睡 7 h、微生命 +0.5、引擎健康；闭包按下标改。
    /// 常用的 Y：3,000 步 + 睡 7 h = 2.2；4,500 步 + 睡 5 h = 1.65 + 1.3 = 2.95；4,000 步 + 睡 5 h = 3.5（表口径上界）。
    static func days(
        _ range: ClosedRange<Int> = 0...90, _ configure: (Int, inout ActionDayFixtures.DayDraft) -> Void = { _, _ in }
    ) -> [ActionDay] {
        F.series(range) { index, draft in
            draft.steps = 9_000
            configure(index, &draft)
        }
    }

    static func calibrate(
        _ days: [ActionDay], revised: Set<Int> = []
    ) -> (state: TriggerCalibrationState, run: TriggerCalibrationRun) {
        TriggerCalibrator.calibrate(days: days, firstScoredDayIndex: first, ageYears: 40, revised: revised)
    }

    static func point(_ run: TriggerCalibrationRun, _ source: TriggerSource, _ value: Double) -> GridPoint? {
        run.grid.first { $0.source == source && $0.value == value }
    }

    static func episodes(_ run: TriggerCalibrationRun, _ source: TriggerSource) -> [Int] {
        run.grid.filter { $0.source == source }.map(\.episodes)
    }

    @Test("校准：率 = 上升沿 × 30 / 计数日；暂停日与急性激活日不进分母、不断开一段")
    func rateSkipsPausedAndAcuteDays() {
        // 上升沿：第一天就成立也算一次。
        #expect(TriggerCalibrator.episodes([]) == 0)
        #expect(TriggerCalibrator.episodes([true]) == 1)
        #expect(TriggerCalibrator.episodes([true, true, false, true]) == 2)
        #expect(TriggerCalibrator.episodes([false, true, true, false, false, true, true]) == 2)

        let days = Self.days { index, draft in
            // 一段跨过暂停日：20、21、23 是 Y = 2.2，22 是 TRAINING。21 与 23 成立，22 跳过而不是记「不成立」→ 一次。
            if [20, 21, 23].contains(index) { draft.steps = 3_000 }
            if index == 22 { draft.labels = [.training] }
            // 只在急性日成立：40、41 是 Y = 2.2，41 当夜急性黄 → 41 跳过，这一段不算。
            if [40, 41].contains(index) { draft.steps = 3_000 }
            if index == 41 || (50...53).contains(index) { draft.engine = F.engine(yellow: true) }
            // 60 当夜红：被 R3 撤销时不算急性；不撤销时 60–66 都是急性激活日。
            if index == 60 { draft.engine = F.engine(red: true) }
        }

        // 分母 = 60 − 1（暂停 22）− 5（急性黄 41、50–53）= 54；上升沿 1 → 率 30 / 54 ≤ 1。
        let revised = Self.calibrate(days, revised: [60])
        #expect(Self.point(revised.run, .behaviorAge, 1.5) == GridPoint(source: .behaviorAge, value: 1.5, episodes: 1, countedDays: 54))
        #expect(revised.state.thresholds.behaviorAgeYears == 1.5 && revised.state.outcomes[.behaviorAge] == .calibrated)
        // 红夜不撤销：60–66 再少 7 个计数日。
        let unrevised = Self.calibrate(days)
        #expect(Self.point(unrevised.run, .behaviorAge, 1.5) == GridPoint(source: .behaviorAge, value: 1.5, episodes: 1, countedDays: 47))
    }

    @Test("校准：取满足 ≤ 1 / 30 的最小网格值")
    func choosesSmallestPassingGridValue() {
        let days = Self.days { index, draft in
            // 触发 2：三段 Y = 2.2（θ₂ ≤ 2.0 成立）、一段 Y = 2.95（θ₂ ≤ 2.5 成立），各两天。
            if [20, 21, 30, 31, 40, 41].contains(index) { draft.steps = 3_000 }
            if [50, 51].contains(index) {
                draft.steps = 4_500
                draft.tst = 5 * 3_600
            }
            // 触发 3：两段 7 天的 −1.0（60 日中位 0.5）：7 日均值最低到 −1.0。
            if (40...46).contains(index) || (55...61).contains(index) { draft.microlives = -1.0 }
        }
        let (state, run) = Self.calibrate(days)

        // θ₂：1.5 / 2.0 各 4 次（4 × 30 > 60）、2.5 起 ≤ 1 次 → 取 2.5，不取同样满足的 3.0 / 3.5。
        #expect(Self.episodes(run, .behaviorAge) == [4, 4, 1, 0, 0])
        #expect(run.grid.filter { $0.source == .behaviorAge }.allSatisfy { $0.countedDays == 60 })
        // m₃：可评估计数日 33；1.0 / 1.25 各 2 次（60 > 33）、1.5 起 0 次（均值 −1.0 不严格低于 0.5 − 1.5）→ 取 1.5。
        #expect(Self.episodes(run, .microlifeDip) == [2, 2, 0, 0])
        #expect(run.grid.filter { $0.source == .microlifeDip }.allSatisfy { $0.countedDays == 33 })

        #expect(state.thresholds == TriggerThresholds(behaviorAgeYears: 2.5, microlifeMargin: 1.5))
        #expect(state.outcomes == [.behaviorAge: .calibrated, .microlifeDip: .calibrated])
        #expect(state.firstScoredDayIndex == Self.first)
        #expect(run.chosen == state.thresholds && run.outcomes == state.outcomes)
        #expect(run.firstScoredDayIndex == Self.first && run.window == Self.window)
        // 网格：θ₂ 升序在前、m₃ 升序在后，全都记下（审计用）。
        typealias C = ActionConstants.Calibration
        #expect(run.grid.map(\.source) == Array(repeating: .behaviorAge, count: 5) + Array(repeating: .microlifeDip, count: 4))
        #expect(run.grid.map(\.value) == C.behaviorAgeGrid + C.microlifeMarginGrid)
    }

    @Test("校准：全网格都超 → 最严值 + cappedAtStrictest")
    func allGridValuesExceed() {
        let days = Self.days { index, draft in
            // 触发 2：三段 Y = 3.5（表口径上界），θ₂ = 3.5 也成立 → 每个网格值 3 次（90 > 60）。
            if [20, 21, 35, 36, 50, 51].contains(index) {
                draft.steps = 4_000
                draft.tst = 5 * 3_600
            }
            // 触发 3：两段 7 天的 −5（深跌），m₃ = 2.0 也成立 → 每个网格值 2 次（60 > 33）。
            if (40...46).contains(index) || (55...61).contains(index) { draft.microlives = -5 }
        }
        let (state, run) = Self.calibrate(days)
        #expect(Self.episodes(run, .behaviorAge) == [3, 3, 3, 3, 3])
        #expect(Self.episodes(run, .microlifeDip) == [2, 2, 2, 2])
        #expect(state.thresholds == TriggerThresholds(behaviorAgeYears: 3.5, microlifeMargin: 2.0))
        #expect(state.outcomes == [.behaviorAge: .cappedAtStrictest, .microlifeDip: .cappedAtStrictest])
    }

    @Test("校准：可评估计数日 < 30 → 规格值 + insufficientData（触发 3 前 28 天不可评估是常态）")
    func insufficientCountedDaysKeepsSpec() {
        // 平常序列：触发 3 的可评估计数日只有 33——窗的前 27 天凑不够 28 个 60 日中位样本。
        let plain = Self.calibrate(Self.days())
        #expect(Self.point(plain.run, .microlifeDip, 1.0)?.countedDays == 60 - 27)
        #expect(plain.state.thresholds == .spec)
        #expect(plain.state.outcomes == [.behaviorAge: .calibrated, .microlifeDip: .calibrated])

        // 窗首 4 天 TRAVEL（暂停）：第 28 个样本推迟到第 41 天 → 29 < 30 → 保持规格值，即使窗里有一段深跌。
        let travel = Self.calibrate(Self.days { index, draft in
            if (10...13).contains(index) { draft.labels = [.travel] }
            if (50...56).contains(index) { draft.microlives = -5 }
        })
        #expect(Self.point(travel.run, .microlifeDip, 1.0)?.countedDays == 29)
        #expect(Self.episodes(travel.run, .microlifeDip) == [1, 1, 1, 1])
        #expect(travel.state.thresholds.microlifeMargin == TriggerThresholds.spec.microlifeMargin)
        #expect(travel.state.outcomes[.microlifeDip] == .insufficientData)
        // 触发 2 各自判：56 个计数日，照常校准。
        #expect(Self.point(travel.run, .behaviorAge, 1.5)?.countedDays == 56)
        #expect(travel.state.outcomes[.behaviorAge] == .calibrated)

        // 触发 2：窗首 31 天没有步数（Y 缺）→ 29 个可评估计数日 → 保持 1.5，即使其余日子里 θ₂ = 3.5 都成立 4 次。
        let sparse = Self.calibrate(Self.days { index, draft in
            if (10...40).contains(index) { draft.steps = nil }
            if [45, 46, 50, 51, 55, 56, 60, 61].contains(index) {
                draft.steps = 4_000
                draft.tst = 5 * 3_600
            }
        })
        #expect(Self.point(sparse.run, .behaviorAge, 3.5) == GridPoint(source: .behaviorAge, value: 3.5, episodes: 4, countedDays: 29))
        #expect(sparse.state.thresholds.behaviorAgeYears == TriggerThresholds.spec.behaviorAgeYears)
        #expect(sparse.state.outcomes[.behaviorAge] == .insufficientData)
    }

    @Test("校准时机：第 59 天不跑、第 60 天跑、同一首个打分日不重跑、首个打分日变了重跑")
    func dueTiming() {
        let initial = TriggerCalibrationState.initial
        #expect(!TriggerCalibrator.isDue(state: initial, firstScoredDayIndex: 10, todayDayIndex: 10 + 59))
        #expect(TriggerCalibrator.isDue(state: initial, firstScoredDayIndex: 10, todayDayIndex: 10 + 60))
        // 到期那天没结算：之后首次结算补跑。
        #expect(TriggerCalibrator.isDue(state: initial, firstScoredDayIndex: 10, todayDayIndex: 200))
        #expect(!TriggerCalibrator.isDue(state: initial, firstScoredDayIndex: nil, todayDayIndex: 200))

        let calibrated = Self.calibrate(Self.days()).state
        #expect(calibrated.firstScoredDayIndex == 10)
        #expect(!TriggerCalibrator.isDue(state: calibrated, firstScoredDayIndex: 10, todayDayIndex: 70))
        #expect(!TriggerCalibrator.isDue(state: calibrated, firstScoredDayIndex: 10, todayDayIndex: 400))
        // 重新冷启动：首个打分日变成 120 → 第 179 天不跑、第 180 天跑。
        #expect(!TriggerCalibrator.isDue(state: calibrated, firstScoredDayIndex: 120, todayDayIndex: 179))
        #expect(TriggerCalibrator.isDue(state: calibrated, firstScoredDayIndex: 120, todayDayIndex: 180))

        // 裁定 R-A25：旧口径（只数有结算的日子）两个触发都 insufficientData——回填窗上的空跑——不作数，按新口径重跑一次；
        // 新口径的、或旧口径里有一个触发校准出了值的，作数（只校准一次）。
        let burned = TriggerCalibrationState(
            firstScoredDayIndex: 10, thresholds: .spec, outcomes: [.behaviorAge: .insufficientData, .microlifeDip: .insufficientData]
        )
        #expect(!burned.isBinding && TriggerCalibrator.isDue(state: burned, firstScoredDayIndex: 10, todayDayIndex: 400))
        var rerun = burned
        rerun.countsUnsettledRows = true
        #expect(rerun.isBinding && !TriggerCalibrator.isDue(state: rerun, firstScoredDayIndex: 10, todayDayIndex: 400))
        var partly = burned
        partly.outcomes[.behaviorAge] = .calibrated
        #expect(partly.isBinding && !TriggerCalibrator.isDue(state: partly, firstScoredDayIndex: 10, todayDayIndex: 400))
        #expect(!TriggerCalibrationState.initial.isBinding)

        // 重校之前，新的首个打分日下用规格值，不沿用上一次冷启动的校准值。
        let stricter = TriggerCalibrationState(
            firstScoredDayIndex: 10, thresholds: TriggerThresholds(behaviorAgeYears: 3.0, microlifeMargin: 2.0),
            outcomes: [.behaviorAge: .calibrated, .microlifeDip: .cappedAtStrictest]
        )
        #expect(stricter.thresholds(forFirstScoredDayIndex: 10) == TriggerThresholds(behaviorAgeYears: 3.0, microlifeMargin: 2.0))
        #expect(stricter.thresholds(forFirstScoredDayIndex: 120) == .spec)
        #expect(stricter.thresholds(forFirstScoredDayIndex: nil) == .spec)
        #expect(initial.thresholds(forFirstScoredDayIndex: 10) == .spec)
    }

    @Test("校准只看首 60 天：第 61 天以后的数据改了结果不变")
    func onlyFirstSixtyDays() {
        func base(_ index: Int, _ draft: inout ActionDayFixtures.DayDraft) {
            if [20, 21, 30, 31, 40, 41].contains(index) { draft.steps = 3_000 }
            if (40...46).contains(index) { draft.microlives = -1.0 }
        }
        let days = Self.days(0...120, base)
        let original = Self.calibrate(days)

        // 窗外（首个打分日之前、第 61 天及以后）改得面目全非：高 Y、深跌、暂停标签、红夜——第 8 天的红若进了窗，
        // 会让第 10–14 天变成急性日。
        let rewritten = Self.calibrate(Self.days(0...120) { index, draft in
            base(index, &draft)
            guard !Self.window.contains(index) else { return }
            draft.steps = 3_000
            draft.tst = 5 * 3_600
            draft.microlives = -5
            if index % 3 == 0 { draft.labels = [.training] }
            if index == 8 || index == 70 { draft.engine = F.engine(red: true) }
        })
        #expect(rewritten.state == original.state && rewritten.run == original.run)
        // 给入顺序无关。
        #expect(Self.calibrate(Array(days.reversed())).run == original.run)

        // 对照：窗内最后两天改了，结果跟着变。
        let tailChanged = Self.calibrate(Self.days(0...120) { index, draft in
            base(index, &draft)
            if [68, 69].contains(index) { draft.steps = 3_000 }
        })
        #expect(tailChanged.run.grid != original.run.grid)
    }
}
