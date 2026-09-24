import Foundation
import Testing
@testable import ModelEngine

@Suite("UnivariateCUSUM 确认层 CUSUM")
struct UnivariateCUSUMTests {

    // MARK: - 夹具

    /// R-9-2 的校准前起始阈值。写成字面量而不是 `EngineParameters.CUSUM.iidInitialThreshold`：
    /// 手算序列（S = 1, 2, 3, 4 …）依赖 h = 3.0，若 Task 1 的常量没同步，只让 `initialStateUsesRuledThreshold`
    /// 一条失败并指明原因，不让整套手算一起崩。
    private static let ruledStartingThreshold = 3.0

    /// 统计量 0、无缺失、无报警记忆的起始状态。
    private func freshState(threshold: Double = ruledStartingThreshold) -> CUSUMState {
        CUSUMState(statistic: 0, threshold: threshold, consecutiveMissing: 0, alarmDay: nil)
    }

    /// 从 startDay 起逐夜推进，dayIndex 连续；nil 表示缺失夜。返回每夜的 step。冻结上限取生产默认。
    private func run(
        _ state: inout CUSUMState,
        residuals: [Double?],
        multiplier: Double = 1.0,
        startDay: Int = 0
    ) -> [CUSUMStep] {
        var steps: [CUSUMStep] = []
        steps.reserveCapacity(residuals.count)
        for (offset, z) in residuals.enumerated() {
            steps.append(UnivariateCUSUM.step(
                &state, residual: z, thresholdMultiplier: multiplier, dayIndex: startDay + offset))
        }
        return steps
    }

    /// 同上，冻结上限显式给定（nil = 不设上限）。
    private func run(
        _ state: inout CUSUMState,
        residuals: [Double?],
        cap: Int?,
        startDay: Int = 0
    ) -> [CUSUMStep] {
        residuals.enumerated().map { offset, z in
            UnivariateCUSUM.step(
                &state, residual: z, thresholdMultiplier: 1.0, dayIndex: startDay + offset, levelFreezeCapDays: cap
            )
        }
    }

    /// 浮点近似相等（全局约束：`abs(a − b) <= tol`）。容差在每处断言旁说明。
    private func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
        abs(a - b) <= tolerance
    }

    private func allApproximatelyEqual(_ a: [Double], _ b: [Double], tolerance: Double) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) <= tolerance }
    }

    // MARK: - 递推与阈值

    @Test("S_t = max(0, S_{t−1} + z_t − 0.5)：手算序列逐位相同，负残差把统计量压回 0 而不是负数")
    func recursionMatchesHandComputation() {
        var state = freshState()
        let steps = run(&state, residuals: [1.0, -2.0, 0.75, 0.25, -1.0])
        // 手算（全部是 2 的幂次分数，二进制精确；容差 1e-12 只防实现里多余的浮点运算）：
        //   0    + 1.0  − 0.5 = 0.5
        //   0.5  − 2.0  − 0.5 = −2.0 → 0
        //   0    + 0.75 − 0.5 = 0.25
        //   0.25 + 0.25 − 0.5 = 0.0
        //   0    − 1.0  − 0.5 = −1.5 → 0
        // 牙齿：k 写成 0 → 第 1 夜 1.0；去掉 max(0, ·) → 第 2 夜 −2.0；k 用错符号 → 第 1 夜 1.5。
        #expect(allApproximatelyEqual(steps.map(\.statistic), [0.5, 0.0, 0.25, 0.0, 0.0], tolerance: 1e-12))
        #expect(isApproximatelyEqual(state.statistic, 0.0, tolerance: 1e-12))
        // 冻结信号 = 统计量 > 0，与是否越阈无关
        #expect(steps.map(\.freezesLevel) == [true, false, true, false, false])
        // 远低于 3.0，任何一夜都不越阈、不红
        #expect(steps.allSatisfy { !$0.isOverThreshold && !$0.isConfirmedRed })
        #expect(state.consecutiveMissing == 0)
        #expect(state.alarmDay == nil)
    }

    @Test("越阈是严格大于：统计量恰等于有效阈值时不越阈，越过后 alarmDay 记当夜")
    func thresholdIsStrict() {
        var state = freshState(threshold: 2.0)
        let steps = run(&state, residuals: [1.5, 1.5, 1.5])
        // S: 1.0, 2.0, 3.0；2.0 == h 不越阈，3.0 > h 越阈。写成 >= 时第 2 夜就越阈。
        #expect(steps.map(\.isOverThreshold) == [false, false, true])
        #expect(state.alarmDay == 2)
    }

    // MARK: - 阶跃检出

    @Test("h = 3.0 下注入 +1.5 阶跃（无噪声）：第 4 夜越阈（≤5 步），第 5 夜确认红色，红色后统计量不清零")
    func stepShiftCrossesWithinFiveNights() throws {
        var state = freshState()
        let steps = run(&state, residuals: Array(repeating: 1.5, count: 6))
        // 每夜净增 1.5 − 0.5 = 1.0：S = 1, 2, 3, 4, 5, 6。
        // 第 3 夜 S = 3.0 == h 不越阈（严格大于）；4 > 3.0 首次越阈（下标 3）；下标 4 次夜仍越阈 → 红；
        // 下标 5 继续红（`step` 不清零，Task 14 才在红色后调 resetDetector）。
        #expect(allApproximatelyEqual(steps.map(\.statistic), [1, 2, 3, 4, 5, 6], tolerance: 1e-12))
        #expect(steps.map(\.isOverThreshold) == [false, false, false, true, true, true])
        #expect(steps.map(\.isConfirmedRed) == [false, false, false, false, true, true])
        let firstOver = try #require(steps.firstIndex { $0.isOverThreshold })
        #expect(firstOver + 1 <= 5)
        #expect(state.alarmDay == 5)
    }

    @Test("100 夜受控 N(0,1) 后注入 N(+1.5, 1) 阶跃：10 夜内越阈（弱断言，固定种子）")
    func noisyStepShiftCrossesWithinTenNights() throws {
        // 弱断言的含义：阶跃后每夜净漂移 +1.0、σ = 1，10 夜累计 ~ N(10, √10)，
        // 忽略反射与更早越阈（两者只会让越阈更早），P(10 夜内不过 3.0) ≈ P(Z < −2.2) ≈ 1.3%。
        // 本机（Darwin libm）此种子在阶跃后第 6 夜越阈、阶跃时 S = 0。固定种子下结果确定；
        // 若换种子落到这 1.3% 里，换一次种子并在此注明。
        var rng = SeededGenerator(seed: 0x5EED_0009_0002)
        var state = freshState()
        var day = 0
        for _ in 0..<100 {
            let s = UnivariateCUSUM.step(
                &state, residual: rng.nextGaussian(), thresholdMultiplier: 1.0, dayIndex: day)
            // 受控期偶发越阈按 ARL 的标准做法清零重新计数
            if s.isOverThreshold { state.resetDetector() }
            day += 1
        }
        var nightsUntilOver: Int?
        for n in 1...20 {
            let s = UnivariateCUSUM.step(
                &state, residual: 1.5 + rng.nextGaussian(), thresholdMultiplier: 1.0, dayIndex: day)
            day += 1
            if s.isOverThreshold {
                nightsUntilOver = n
                break
            }
        }
        let n = try #require(nightsUntilOver, "注入 +1.5 阶跃后 20 夜内未越阈")
        #expect(n <= 10, "阶跃后第 \(n) 夜才越阈，期望 ≤ 10（本机种子实际为 6）")
    }

    @Test("iid N(0,1) 残差、h = 3.0：5 个种子各 1000 夜，每次越阈后清零重新计数，总越阈次数落在 [15, 60]（R-9-4 弱断言）")
    func inControlAlarmCountMatchesARL0Order() {
        // 理论：k = 0.5、h = 3.0 的单边 CUSUM，Siegmund 1985 近似 ARL0 ≈ (e^{2kb} − 2kb − 1) / (2k²)，b = h + 1.166，
        // k = 0.5 时化为 2(e^b − b − 1)，b = 4.166 → 118.6（规格 7.1 目标 120 天，R-9-2 据此把起点从 3.4 改为 3.0；3.4 对应 181，是旧目标 180 天）。
        // 用同一发生器跑 200 个种子 × 5000 夜的经验 ARL0 = 117.4。
        // 5000 夜期望越阈 ≈ 42 次；越阈次数近似 Poisson(42)：P(< 15) < 10⁻⁶、P(> 60) ≈ 0.4%。
        // 本机（Darwin libm）五个种子的计数为 [11, 8, 5, 9, 9]，合计 42。
        // 牙齿：k 写成 0 → S 成为反射随机游走，合计 287；去掉 max(0, ·) → S 漂向 −∞，合计 0；两者都出区间。
        // 这是弱断言：固定种子下确定；换种子约有 0.4% 的概率落到区间外，届时换一次种子并在此注明。
        let seeds: [UInt64] = [0x5EED_0009_0001, 0x5EED_0009_0002, 0x5EED_0009_0003, 0x5EED_0009_0004, 0x5EED_0009_0005]
        var totalAlarms = 0
        var perSeed: [Int] = []
        for seed in seeds {
            var rng = SeededGenerator(seed: seed)
            var state = freshState()
            var alarms = 0
            for day in 0..<1000 {
                let s = UnivariateCUSUM.step(
                    &state, residual: rng.nextGaussian(), thresholdMultiplier: 1.0, dayIndex: day)
                if s.isOverThreshold {
                    alarms += 1
                    state.resetDetector()
                }
            }
            perSeed.append(alarms)
            totalAlarms += alarms
        }
        #expect((15...60).contains(totalAlarms), "5 × 1000 夜越阈 \(totalAlarms) 次（各种子 \(perSeed)），期望约 42 次")
    }

    // MARK: - 缺失与重置

    @Test("缺失夜统计量不变、consecutiveMissing 累加、冻结按原统计量；连续缺失第 15 夜清零并清空 alarmDay，阈值保留")
    func missingNightsResetAfterFourteen() {
        var state = freshState(threshold: 2.0)
        // 先推到 S = 3.0 并越阈：1.5 × 3 → 1, 2, 3；alarmDay = 2
        _ = run(&state, residuals: [1.5, 1.5, 1.5])
        #expect(isApproximatelyEqual(state.statistic, 3.0, tolerance: 1e-12))
        #expect(state.alarmDay == 2)

        // 14 夜缺失（day 3...16）：统计量原样、冻结仍生效、不判越阈也不确认、alarmDay 不动（R-9-1）
        let missing = run(&state, residuals: Array(repeating: nil, count: 14), startDay: 3)
        #expect(missing.count == 14)
        #expect(missing.allSatisfy {
            isApproximatelyEqual($0.statistic, 3.0, tolerance: 1e-12) && $0.freezesLevel && !$0.isOverThreshold && !$0.isConfirmedRed
        })
        #expect(state.consecutiveMissing == 14)
        #expect(isApproximatelyEqual(state.statistic, 3.0, tolerance: 1e-12))
        #expect(state.alarmDay == 2)

        // 第 15 夜缺失（day 17）：> 14 → 清零（写成 >= 时第 14 夜就清零，上面的 allSatisfy 会失败）
        let fifteenth = UnivariateCUSUM.step(&state, residual: nil, thresholdMultiplier: 1.0, dayIndex: 17)
        #expect(state.consecutiveMissing == 15)
        #expect(isApproximatelyEqual(fifteenth.statistic, 0.0, tolerance: 1e-12))
        #expect(!fifteenth.freezesLevel)
        #expect(!fifteenth.isOverThreshold)
        #expect(!fifteenth.isConfirmedRed)
        #expect(state.alarmDay == nil)
        #expect(isApproximatelyEqual(state.threshold, 2.0, tolerance: 1e-12))

        // 第 16 夜缺失：继续计数，统计量保持 0
        _ = UnivariateCUSUM.step(&state, residual: nil, thresholdMultiplier: 1.0, dayIndex: 18)
        #expect(state.consecutiveMissing == 16)
        #expect(isApproximatelyEqual(state.statistic, 0.0, tolerance: 1e-12))

        // 恢复观测：从 0 重新累积，consecutiveMissing 归零
        let back = UnivariateCUSUM.step(&state, residual: 1.5, thresholdMultiplier: 1.0, dayIndex: 19)
        #expect(isApproximatelyEqual(back.statistic, 1.0, tolerance: 1e-12))
        #expect(back.freezesLevel)
        #expect(state.consecutiveMissing == 0)
    }

    @Test("观测夜把 consecutiveMissing 归零：13 缺 + 1 观测 + 13 缺 不触发重置")
    func observationBreaksMissingStreak() {
        var state = freshState()
        _ = run(&state, residuals: [1.5, 1.5])                                       // S = 2.0
        _ = run(&state, residuals: Array(repeating: nil, count: 13), startDay: 2)   // day 2...14
        #expect(state.consecutiveMissing == 13)
        _ = UnivariateCUSUM.step(&state, residual: 0.5, thresholdMultiplier: 1.0, dayIndex: 15)  // S = 2.0 + 0.5 − 0.5
        #expect(state.consecutiveMissing == 0)
        _ = run(&state, residuals: Array(repeating: nil, count: 13), startDay: 16)  // day 16...28
        #expect(state.consecutiveMissing == 13)
        // 若观测夜没有归零，这里会累计到 27 并在第 15 缺（day 17）清零，S 变成 0
        #expect(isApproximatelyEqual(state.statistic, 2.0, tolerance: 1e-12))
    }

    @Test("非有限残差（NaN）按缺失处理：统计量不动、consecutiveMissing 累加，而不是被 max(0, NaN) 静默归零")
    func nonFiniteResidualIsTreatedAsMissing() {
        var state = freshState()
        _ = run(&state, residuals: [1.5, 1.5])                                       // S = 2.0
        let nan = UnivariateCUSUM.step(&state, residual: .nan, thresholdMultiplier: 1.0, dayIndex: 2)
        // 没有守卫时：max(0, 2.0 + NaN − 0.5) = max(0, NaN) 在 Swift 里返回 0，consecutiveMissing 仍为 0
        #expect(isApproximatelyEqual(nan.statistic, 2.0, tolerance: 1e-12))
        #expect(nan.freezesLevel)
        #expect(!nan.isOverThreshold)
        #expect(state.consecutiveMissing == 1)
        let inf = UnivariateCUSUM.step(&state, residual: .infinity, thresholdMultiplier: 1.0, dayIndex: 3)
        #expect(isApproximatelyEqual(inf.statistic, 2.0, tolerance: 1e-12))
        #expect(state.consecutiveMissing == 2)
    }

    @Test("resetDetector() 清零统计量、alarmDay 与本段连续 > 0 的天数，保留阈值与缺失计数（供 >14 天重置、R3 撤销、红色后共用）")
    func resetDetectorKeepsThresholdAndMissingCount() {
        var state = CUSUMState(statistic: 4.25, threshold: 2.75, consecutiveMissing: 3, alarmDay: 9, positiveStreakDays: 12)
        state.resetDetector()
        #expect(state == CUSUMState(statistic: 0, threshold: 2.75, consecutiveMissing: 3, alarmDay: nil))
        #expect(state.positiveStreakDays == nil)
    }

    // MARK: - 冻结上限（控制者裁定 R4-5-1）

    @Test("本段天数：统计量 > 0 的日子逐日加一（观测夜与缺失夜都计），回到 0 清成 nil，下一段从 1 重新计；从不存 0")
    func positiveStreakCountsCalendarDays() {
        // S: 0.5, 1.0, 1.0（缺失）, 1.0（缺失）, 1.5, 0（−3 压回）, 0.25, 0.25（缺失）
        let residuals: [Double?] = [1.0, 1.0, nil, nil, 1.0, -3.0, 0.75, nil]
        var state = freshState(threshold: 100)
        var streaks: [Int?] = []
        for (day, z) in residuals.enumerated() {
            _ = UnivariateCUSUM.step(&state, residual: z, thresholdMultiplier: 1.0, dayIndex: day, levelFreezeCapDays: nil)
            streaks.append(state.positiveStreakDays)
        }
        // 牙齿：缺失夜不计 → [1, 2, 2, 2, 3, …]；回到 0 存 0 而不是 nil → 第 6 夜 0；下一段不重计 → 第 7 夜 6。
        #expect(streaks == [1, 2, 3, 4, 5, nil, 1, 2])
    }

    @Test("上限 L：本段第 1…L 天冻结、第 L + 1 天起不冻结；统计量、越阈、确认与不设上限逐夜相同（上限只改冻结信号）")
    func capReleasesFreezeWithoutTouchingDetection() {
        // 残差 1.5 × 12：S = 1…12，h = 3 → 第 3 夜起越阈、第 4 夜起确认（调用方没有清零，统计量一直累积）。
        let residuals: [Double?] = Array(repeating: 1.5, count: 12)
        var unbounded = freshState()
        var capped = freshState()
        var never = freshState()
        let free = run(&unbounded, residuals: residuals, cap: nil)
        let five = run(&capped, residuals: residuals, cap: 5)
        let zero = run(&never, residuals: residuals, cap: 0)
        for other in [five, zero] {
            #expect(other.map(\.statistic) == free.map(\.statistic))
            #expect(other.map(\.isOverThreshold) == free.map(\.isOverThreshold))
            #expect(other.map(\.isConfirmedRed) == free.map(\.isConfirmedRed))
        }
        #expect(free.allSatisfy { $0.freezesLevel })
        // 牙齿：写成 < L → 只冻 4 天；本段天数从 0 起算 → 冻 6 天。
        #expect(five.map(\.freezesLevel) == Array(repeating: true, count: 5) + Array(repeating: false, count: 7))
        #expect(zero.allSatisfy { !$0.freezesLevel })
        #expect(capped.positiveStreakDays == 12)
        #expect(unbounded == capped && capped == never)
    }

    @Test("越过上限落在缺失夜也照样解冻（按日历天，缺失不让冻结多出上限）；缺失 >14 夜的重置连同本段天数清掉")
    func capCountsMissingNightsAndMissingResetClearsStreak() {
        var state = freshState(threshold: 100)
        // 第 0、1 夜观测（S = 1, 2），第 2…16 夜缺失：第 2…3 夜是本段第 3…4 天（L = 4，冻结），第 4 夜起本段第 5 天（解冻）；
        // 第 16 夜是连续第 15 个缺失夜 → 清零，本段天数清成 nil。
        let steps = run(&state, residuals: [1.5, 1.5] + Array(repeating: nil, count: 15), cap: 4)
        #expect(steps.map(\.freezesLevel) == [true, true, true, true] + Array(repeating: false, count: 13))
        #expect(steps[15].statistic == 2.0 && steps[16].statistic == 0)
        #expect(state.positiveStreakDays == nil)
        // 恢复观测：新的一段从 1 起，重新冻结。
        let back = UnivariateCUSUM.step(&state, residual: 1.5, thresholdMultiplier: 1.0, dayIndex: 17, levelFreezeCapDays: 4)
        #expect(back.freezesLevel)
        #expect(state.positiveStreakDays == 1)
    }

    @Test("调用方清零（红色当夜、R3 撤销、重置）后下一段重新冻结 L 天：冻结信号仍按清零前的统计量与本段天数给")
    func callerResetRestartsFreezeWindow() {
        var state = freshState(threshold: 100)
        let first = run(&state, residuals: Array(repeating: 1.5, count: 6), cap: 3)
        #expect(first.map(\.freezesLevel) == [true, true, true, false, false, false])
        #expect(state.positiveStreakDays == 6)
        state.resetDetector()   // Task 14：红色当夜确认后清零
        let second = run(&state, residuals: Array(repeating: 1.5, count: 4), cap: 3, startDay: 6)
        #expect(second.map(\.freezesLevel) == [true, true, true, false])
        #expect(state.positiveStreakDays == 4)
    }

    @Test("生产默认上限 = 裁定值 28 天（R4-5-1）：不传上限时本段第 1…28 天冻结、第 29 天起不冻结")
    func defaultCapIsRuledValue() {
        var state = freshState(threshold: 100)
        let steps = run(&state, residuals: Array(repeating: 1.5, count: 30))
        #expect(steps.map(\.freezesLevel) == Array(repeating: true, count: 28) + [false, false])
    }

    @Test("旧快照（2.6.0，无 positiveStreakDays 键）解得开：解出 nil、下一夜从 1 起算；nil 时不写键，统计量为 0 的状态与 2.6.0 同形")
    func legacyStateDecodes() throws {
        let legacy = Data(#"{"alarmDay":7,"consecutiveMissing":0,"statistic":2.5,"threshold":4.25}"#.utf8)
        var state = try JSONDecoder().decode(CUSUMState.self, from: legacy)
        #expect(state == CUSUMState(statistic: 2.5, threshold: 4.25, consecutiveMissing: 0, alarmDay: 7))
        #expect(state.positiveStreakDays == nil)
        _ = UnivariateCUSUM.step(&state, residual: 1.0, thresholdMultiplier: 1.0, dayIndex: 8, levelFreezeCapDays: 1)
        #expect(state.positiveStreakDays == 1)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let calm = String(decoding: try encoder.encode(CUSUMState.initial(threshold: 4.25)), as: UTF8.self)
        #expect(calm == #"{"consecutiveMissing":0,"statistic":0,"threshold":4.25}"#)
        #expect(try JSONDecoder().decode(CUSUMState.self, from: encoder.encode(state)) == state)
    }

    // MARK: - 红色确认

    @Test("连续两夜越阈才确认红色：越阈→回落→越阈 不是红；越阈→缺失→越阈 也不是红；越阈→越阈 是红且之后统计量不清零")
    func redRequiresTwoConsecutiveObservedNights() {
        // 序列 A（h = 2.0）：1.5, 1.5, 1.5 → S = 1, 2, 3（day 2 越阈，alarmDay = 2）；
        // −3.0 → S = 0（回落，alarmDay 清空）；1.5, 1.5 → S = 1, 2（不越阈）；1.5 → S = 3（day 6 首次越阈）
        var a = freshState(threshold: 2.0)
        let stepsA = run(&a, residuals: [1.5, 1.5, 1.5, -3.0, 1.5, 1.5, 1.5])
        #expect(stepsA.map(\.isOverThreshold) == [false, false, true, false, false, false, true])
        #expect(stepsA.allSatisfy { !$0.isConfirmedRed })
        #expect(a.alarmDay == 6)

        // 序列 B：day 2 越阈 → day 3 缺失（S 不变 3.0，不判越阈，alarmDay 仍为 2）→ day 4 观测 0.5（S = 3.0 越阈）
        // day 4 的 alarmDay(2) ≠ 3，所以不是红，只重记 alarmDay = 4（R-9-1）
        var b = freshState(threshold: 2.0)
        let stepsB = run(&b, residuals: [1.5, 1.5, 1.5, nil, 0.5])
        #expect(stepsB.map(\.isOverThreshold) == [false, false, true, false, true])
        #expect(stepsB.allSatisfy { !$0.isConfirmedRed })
        #expect(b.alarmDay == 4)

        // 序列 C：day 2 越阈 → day 3 观测 0.5（S = 3.0 仍越阈）→ 红；day 4 观测 0.5 仍越阈 → 仍红，统计量未清零
        // 若 step 在红色当夜自己清零，day 4 的 S = 0.5 就不越阈、不红。
        var c = freshState(threshold: 2.0)
        let stepsC = run(&c, residuals: [1.5, 1.5, 1.5, 0.5, 0.5])
        #expect(stepsC.map(\.isOverThreshold) == [false, false, true, true, true])
        #expect(stepsC.map(\.isConfirmedRed) == [false, false, false, true, true])
        #expect(isApproximatelyEqual(c.statistic, 3.0, tolerance: 1e-12))
        #expect(c.alarmDay == 4)
    }

    // MARK: - R0 阈值倍数

    @Test("thresholdMultiplier 1.5（R0）：同一序列越阈更晚、统计量本身不变、倍数不写回阈值；带标签夜落在 h 与 1.5h 之间会打断确认链")
    func multiplierDelaysCrossingAndBreaksChain() throws {
        // 同一序列 1.5 × 8 → S = 1...8。h = 3.0：S = 4 越阈（下标 3）；有效阈 4.5：S = 4 不越、S = 5 越阈（下标 4）。
        // 1.5 = EngineParameters.AcuteRules.contextThresholdMultiplier（规格 7.1 R0），这里写字面量以免手算随常量漂移。
        let residuals: [Double?] = Array(repeating: 1.5, count: 8)
        var plain = freshState()
        var scaled = freshState()
        let plainSteps = run(&plain, residuals: residuals, multiplier: 1.0)
        let scaledSteps = run(&scaled, residuals: residuals, multiplier: 1.5)
        #expect(allApproximatelyEqual(plainSteps.map(\.statistic), scaledSteps.map(\.statistic), tolerance: 1e-12))
        let firstPlain = try #require(plainSteps.firstIndex { $0.isOverThreshold })
        let firstScaled = try #require(scaledSteps.firstIndex { $0.isOverThreshold })
        #expect(firstPlain == 3)
        #expect(firstScaled == 4)
        #expect(firstScaled > firstPlain)
        #expect(isApproximatelyEqual(scaled.threshold, Self.ruledStartingThreshold, tolerance: 1e-12))

        // 确认链：h = 2.0。day 2 越阈（S = 3.0）；day 3 带标签（×1.5 → 有效阈 3.0），残差 0.25 → S = 2.75 不越阈，alarmDay 清空；
        // day 4 无标签，残差 0.75 → S = 3.0 越阈，但只是首次越阈，不是红。
        // 若倍数被忽略：day 3 的 2.75 > 2.0 越阈，day 4 就成了红。
        var chain = freshState(threshold: 2.0)
        _ = run(&chain, residuals: [1.5, 1.5, 1.5])
        #expect(chain.alarmDay == 2)
        let labeled = UnivariateCUSUM.step(&chain, residual: 0.25, thresholdMultiplier: 1.5, dayIndex: 3)
        #expect(isApproximatelyEqual(labeled.statistic, 2.75, tolerance: 1e-12))
        #expect(!labeled.isOverThreshold)
        #expect(labeled.freezesLevel)   // 统计量 > 0，冻结与是否越阈无关
        #expect(chain.alarmDay == nil)
        let after = UnivariateCUSUM.step(&chain, residual: 0.75, thresholdMultiplier: 1.0, dayIndex: 4)
        #expect(isApproximatelyEqual(after.statistic, 3.0, tolerance: 1e-12))
        #expect(after.isOverThreshold)
        #expect(!after.isConfirmedRed)
        #expect(chain.alarmDay == 4)
    }

    // MARK: - 确定性与持久化

    @Test("同一残差序列跑两次状态与逐夜输出逐位相同；JSON 编解码往返后 == 成立（含 alarmDay 非 nil、consecutiveMissing 非 0 的状态）")
    func replayDeterminismAndCodableRoundTrip() throws {
        var rng = SeededGenerator(seed: 42)
        // 300 夜，每 17 夜插一个缺失，覆盖缺失分支但不触发 >14 重置
        let residuals: [Double?] = (0..<300).map { i in i % 17 == 0 ? nil : rng.nextGaussian() }
        var first = freshState()
        var second = freshState()
        let stepsFirst = run(&first, residuals: residuals)
        let stepsSecond = run(&second, residuals: residuals)
        #expect(first == second)
        #expect(stepsFirst == stepsSecond)

        let encoded = try JSONEncoder().encode(first)
        let decoded = try JSONDecoder().decode(CUSUMState.self, from: encoded)
        #expect(decoded == first)

        // alarmDay 非 nil、consecutiveMissing 非 0 的状态也要往返
        var alarmed = freshState(threshold: 2.0)
        _ = run(&alarmed, residuals: [1.5, 1.5, 1.5, nil, nil])
        #expect(alarmed.alarmDay == 2)
        #expect(alarmed.consecutiveMissing == 2)
        let alarmedEncoded = try JSONEncoder().encode(alarmed)
        #expect(try JSONDecoder().decode(CUSUMState.self, from: alarmedEncoded) == alarmed)
    }

    // MARK: - 初值与常量

    @Test("CUSUMState.initial 用 R-9-2 的校准前起点 h = 3.0，其余归零；可指定阈值")
    func initialStateUsesRuledThreshold() {
        // 失败即 Task 1 的 EngineParameters.CUSUM.iidInitialThreshold 尚未按 R-9-2 从 3.4 改为 3.0：改 Task 1 的常量，不改本测试。
        #expect(CUSUMState.initial() == CUSUMState(statistic: 0, threshold: 3.0, consecutiveMissing: 0, alarmDay: nil))
        #expect(isApproximatelyEqual(CUSUMState.initial().threshold, Self.ruledStartingThreshold, tolerance: 1e-12))
        #expect(isApproximatelyEqual(CUSUMState.initial(threshold: 2.75).threshold, 2.75, tolerance: 1e-12))
    }

    @Test("redConfirmationNights 必须是 2：实现用 alarmDay == dayIndex − 1 硬编码「次夜」，改常量必须同时改实现")
    func redConfirmationNightsIsTwo() {
        // 契约的 CUSUMState 没有连续越阈计数字段，只记最近一个越阈夜；「连续 N 夜」在 N = 2 时等价于
        // alarmDay == dayIndex − 1。这条把常量与实现的耦合钉住：改成 3 而不改实现，会在这里失败而不是静默放行。
        #expect(EngineParameters.CUSUM.redConfirmationNights == 2)
    }
}
