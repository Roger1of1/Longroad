import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

@Suite("SWCBand HRV 决策带")
struct SWCBandTests {

    // MARK: - 夹具

    /// 固定纪元起点,引擎内外都不用 Date()。每行相隔 1 天。
    private static let epoch: TimeInterval = 1_700_000_000

    /// 基线均值(ln ms)。夹具围绕它对称构造,使均值精确等于它。
    private static let m = 3.8

    /// 构造一行。全部 21 个存储属性显式传入,按契约声明顺序,不依赖 Task 1 是否给了默认值。
    private func row(
        _ day: Int,
        ln: Double?,
        isScored: Bool = true,
        isCalibrating: Bool = false,
        labels: Set<ContextLabel> = []
    ) -> FeatureRow {
        FeatureRow(
            cycleID: CycleID("c\(day)"),
            cycleStart: Date(timeIntervalSince1970: Self.epoch + Double(day) * 86_400),
            timezoneOffset: 0,
            labels: labels,
            lnRMSSD: ln,
            sleepRHR: nil,
            spo2: nil,
            skinTemp: nil,
            isCalibrating: isCalibrating,
            isScored: isScored,
            totalSleepTime: nil,
            remTime: nil,
            slowWaveTime: nil,
            respiratoryRate: nil,
            sleepOnset: nil,
            sleepEnd: nil,
            strain: nil,
            steps: nil,
            walkingSpeed: nil,
            vo2Max: nil,
            standHours: nil
        )
    }

    /// 浮点近似相等(全局约束:`abs(a − b) <= tol`)。容差在每处断言旁说明。
    private func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
        abs(a - b) <= tolerance
    }

    /// 夹具 A(29 行):rows 0..<12 交替 m+δ / m−δ(6 对),rows 12..<28 = m,row 28 = 当夜 `today`。
    /// rows[0..<28] 的 28 个值:mean = m,sampleSD = √(12δ²/27) = 2δ/3。δ = 0.12 → 0.08;δ = 0.30 → 0.20。
    private func fixtureA(delta: Double, today: Double) -> [FeatureRow] {
        var rows: [FeatureRow] = []
        for i in 0..<12 { rows.append(row(i, ln: i % 2 == 0 ? Self.m + delta : Self.m - delta)) }
        for i in 12..<28 { rows.append(row(i, ln: Self.m)) }
        rows.append(row(28, ln: today))
        return rows
    }

    /// 夹具 B(29 行):rows 0..<26 交替 ±0.3(13 对),row 26 = m,row 27 = 待测行,row 28 = 当夜 m。
    /// 剔除 row 27 后 27 个值:mean = m,sampleSD = √(26·0.09/26) = 0.3 → SWC = 0.15。
    /// 若 row 27(值 m+3)被纳入:28 个值 mean = 109.4/28 = 3.907142857142857,
    /// 偏差平方和 = 13·0.19286² + 13·0.40714² + 0.10714² + 2.89286² = 11.01857…,
    /// sampleSD = √(11.01857/27) = 0.6388233230676835 → SWC = 0.31941166153384176。
    private func fixtureB(row27: FeatureRow) -> [FeatureRow] {
        var rows: [FeatureRow] = []
        for i in 0..<26 { rows.append(row(i, ln: i % 2 == 0 ? Self.m + 0.3 : Self.m - 0.3)) }
        rows.append(row(26, ln: Self.m))
        rows.append(row27)
        rows.append(row(28, ln: Self.m))
        return rows
    }

    /// 残差夹具:第 i 行有效当且仅当 i % 7 ∈ validResidues;任意连续 7 行恰好含 validResidues.count 个有效夜。
    /// 无效夜未打分、值 9.0 作哨兵(若被算进均值,位置会变成 .above)。
    private func residueRows(count: Int, validResidues: Set<Int>, value: Double = 3.85) -> [FeatureRow] {
        (0..<count).map { i in
            validResidues.contains(i % 7) ? row(i, ln: value) : row(i, ln: 9.0, isScored: false)
        }
    }

    /// Kiviniemi 夹具(13 行):rows 0、1 = 9.0 有效哨兵(10 日窗若多取一格,均值与 SD 都会被拉爆),
    /// rows 2..<12 = 10 日窗 `window`,row 12 = 当夜 `todayValue`。t = 12。
    private func kiviniemiRows(window: [Double], todayValue: Double) -> [FeatureRow] {
        var rows = [row(0, ln: 9.0), row(1, ln: 9.0)]
        for (offset, value) in window.enumerated() { rows.append(row(2 + offset, ln: value)) }
        rows.append(row(12, ln: todayValue))
        return rows
    }

    /// 10 日窗:5 × 3.7 与 5 × 3.9 交替,row 10 = 3.7、row 11 = 3.9 收尾,所以当夜低于 3.9 也不构成连续下降。
    /// mean = 3.8,sampleSD = √(0.1/9) = 0.10540925533894584,阈值 = 3.694590744661054。
    private static let alternatingWindow: [Double] = [3.7, 3.9, 3.7, 3.9, 3.7, 3.9, 3.7, 3.9, 3.7, 3.9]

    /// 10 日窗:rows 2...9 交替,row 10 = 3.9、row 11 = 3.85(两夜递减,供当夜接上第三夜)。
    /// 多重集 = 4 × 3.7、5 × 3.9、1 × 3.85:mean = 3.815,sampleSD = 0.10013879257199855,阈值 = 3.7148612074280014。
    private static let decliningWindow: [Double] = [3.7, 3.9, 3.7, 3.9, 3.7, 3.9, 3.7, 3.9, 3.9, 3.85]

    /// 断链窗:row 9 = 3.95、row 10 = 3.9、row 11 = 3.85——按下标严格,row 11(设为 TRAVEL)无效即断链;
    /// 若实现错误地跳过无效夜去比较「最近两个有效夜」(row 10、row 9),3.8 < 3.9 < 3.95 会被误判为下降(审查发现 3)。
    private static let brokenChainWindow: [Double] = [3.7, 3.9, 3.7, 3.9, 3.7, 3.9, 3.7, 3.95, 3.9, 3.85]

    /// 确定性伪波动序列(不依赖随机数):值随 i 起伏,固定位置撒标签与未打分夜。
    private func syntheticRows(count: Int) -> [FeatureRow] {
        (0..<count).map { i in
            let value = 3.8 + 0.08 * Double(i % 5) - 0.06 * Double(i % 3) + 0.01 * Double(i % 7)
            var labels: Set<ContextLabel> = []
            if i % 11 == 0 { labels.insert(.travel) }
            if i % 17 == 0 { labels.insert(.exogenous) }
            if i % 13 == 0 { labels.insert(.training) }
            return row(i, ln: value, isScored: i % 19 != 0, labels: labels)
        }
    }

    /// 以 9.0 哨兵为底的 `0...53`(给「位置与 7 日窗」几条用):R-F1 起建立之后每天重算,若底全是有效哨兵,第 60 天的重算窗
    /// rows[32..<60] 就有 20 多个 9.0,种子带会被换掉。所以 rows 32...52 改成未打分(不进任何窗),只留 row 53 一个紧挨着 7 日窗的有效
    /// 哨兵——7 日窗多取一格照样被它拉高;重算窗里有效夜 < 14,种子带原样保留。
    private func sentinelBase() -> [FeatureRow] {
        (0...53).map { i in (32...52).contains(i) ? row(i, ln: 9.0, isScored: false) : row(i, ln: 9.0) }
    }

    /// 从未建立状态把第 0 到第 t 天逐日推进,返回最终状态与每日输出。
    private func run(
        _ rows: [FeatureRow],
        upTo t: Int,
        labelOverrides: [Int: ContextLabel] = [:]
    ) -> (state: SWCState, steps: [SWCStep]) {
        var state = SWCState()
        var steps: [SWCStep] = []
        for day in 0...t {
            steps.append(SWCBand.step(&state, rows: rows, at: day, labelOverrides: labelOverrides))
        }
        return (state, steps)
    }

    // MARK: - 常量(规格给了数值的十三个在 Task 1 的 EngineParametersTests 里钉死,这里只钉本任务的两个裁定值)

    @Test("SWC 裁定值:建立/重算窗最少 14 夜、Kiviniemi 窗最少 5 夜,且都不超过各自窗长")
    func rulingConstants() {
        #expect(EngineParameters.SWC.baselineMinimumValidNights == 14)
        #expect(EngineParameters.SWC.kiviniemiMinimumValidNights == 5)
        // 门槛不能超过窗长,否则带永远建不起来 / 均值分支永远 false
        #expect(EngineParameters.SWC.baselineMinimumValidNights <= EngineParameters.SWC.establishmentWindowCycles)
        #expect(EngineParameters.SWC.baselineMinimumValidNights <= EngineParameters.SWC.recomputeWindowCycles)
        // R-F1:重算窗与建立窗同为 28 行
        #expect(EngineParameters.SWC.recomputeWindowCycles == EngineParameters.SWC.establishmentWindowCycles)
        #expect(EngineParameters.SWC.kiviniemiMinimumValidNights <= EngineParameters.SWC.kiviniemiWindowCycles)
    }

    // MARK: - 边界与建立

    @Test("t 越界:不改状态,position = .unavailable,不触发(即使重算已到期)")
    func outOfRangeLeavesStateUntouched() {
        let rows = fixtureA(delta: 0.3, today: Self.m)
        // lastRecomputeDay = 0:若越界检查缺失,t = rows.count 会先触发重算再崩在下标上。
        let seeded = SWCState(bandHalfWidth: 0.1, baselineMean: 3.8, lastRecomputeDay: 0)
        for t in [-1, rows.count] {
            var state = seeded
            let step = SWCBand.step(&state, rows: rows, at: t)
            #expect(state == seeded, "t = \(t)")
            #expect(step == SWCStep(position: .unavailable, rolling7Mean: nil, kiviniemiDailyTrigger: false), "t = \(t)")
        }
    }

    @Test("第 0–27 天不建立带:状态全 nil,position = .unavailable;7 日均值本身可算")
    func noBandBeforeDay28() throws {
        let rows = fixtureA(delta: 0.3, today: Self.m)
        let (state, steps) = run(rows, upTo: 27)
        #expect(state == SWCState())
        #expect(steps.count == 28)
        #expect(steps.allSatisfy { $0.position == .unavailable })
        // rows 21...27 全是 m、7 个有效夜 ≥ 5:均值可算,只是没有带可比。
        let steps27Rolling = try #require(steps[27].rolling7Mean)
        #expect(isApproximatelyEqual(steps27Rolling, 3.8, tolerance: 1e-9))
    }

    @Test("第 28 天用 rows[0..<28] 建立:SD = 0.08 → 0.5·SD = 0.04 被下限抬到 0.06")
    func floorAppliesWhenSDIsSmall() throws {
        // 当夜放 9.0 哨兵:若建立窗错误地含当夜,均值会偏到 3.8 + 5.2/29 ≈ 3.979。
        let rows = fixtureA(delta: 0.12, today: 9.0)
        let (state, steps) = run(rows, upTo: 28)
        // 容差 1e-9:值是 0.12 的整数倍,sampleSD 的舍入 ~1e-16。
        let stateHalfWidth = try #require(state.bandHalfWidth)
        #expect(isApproximatelyEqual(stateHalfWidth, 0.06, tolerance: 1e-9))
        let stateMean = try #require(state.baselineMean)
        #expect(isApproximatelyEqual(stateMean, 3.8, tolerance: 1e-9))
        #expect(state.lastRecomputeDay == 28)
        #expect(steps[27].position == .unavailable)
        // 当夜 9.0 进 7 日窗:rows 22...28 = 6 × 3.8 + 9.0 → 4.542857… > 3.86 → .above
        #expect(steps[28].position == .above)
    }

    @Test("SD = 0.20 → SWC = 0.10:0.5·SD 高于下限时下限不干预")
    func halfSDWhenAboveFloor() throws {
        let rows = fixtureA(delta: 0.30, today: 9.0)
        let (state, _) = run(rows, upTo: 28)
        let stateHalfWidth = try #require(state.bandHalfWidth)
        #expect(isApproximatelyEqual(stateHalfWidth, 0.10, tolerance: 1e-9))
        let stateMean = try #require(state.baselineMean)
        #expect(isApproximatelyEqual(stateMean, 3.8, tolerance: 1e-9))
        #expect(state.lastRecomputeDay == 28)
    }

    @Test("带 EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE 的夜不进基线",
          arguments: [ContextLabel.exogenous, .travel, .transientImmune])
    func excludedLabelsLeaveBaseline(label: ContextLabel) throws {
        // row 27 值 m+3 带标签:剔除后 27 值 SD = 0.3 → SWC 0.15、mean 3.8;若纳入 → SWC 0.3194、mean 3.9071
        let rows = fixtureB(row27: row(27, ln: Self.m + 3.0, labels: [label]))
        let (state, _) = run(rows, upTo: 28)
        let stateHalfWidth = try #require(state.bandHalfWidth)
        #expect(isApproximatelyEqual(stateHalfWidth, 0.15, tolerance: 1e-9))
        let stateMean = try #require(state.baselineMean)
        #expect(isApproximatelyEqual(stateMean, 3.8, tolerance: 1e-9))
    }

    @Test("未打分的夜不进基线,即使有 lnRMSSD 值")
    func unscoredNightLeavesBaseline() throws {
        let rows = fixtureB(row27: row(27, ln: Self.m + 3.0, isScored: false))
        let (state, _) = run(rows, upTo: 28)
        let stateHalfWidth = try #require(state.bandHalfWidth)
        #expect(isApproximatelyEqual(stateHalfWidth, 0.15, tolerance: 1e-9))
        let stateMean = try #require(state.baselineMean)
        #expect(isApproximatelyEqual(stateMean, 3.8, tolerance: 1e-9))
    }

    @Test("TRAINING / LATE / WEEKEND 夜照常进基线(规格 5.5 只排除三种标签)",
          arguments: [ContextLabel.training, .late, .weekend])
    func contextLabelsStayInBaseline(label: ContextLabel) throws {
        var rows = fixtureA(delta: 0.30, today: 9.0)
        rows[27] = row(27, ln: Self.m, labels: [label])   // 值不变只加标签
        let (state, _) = run(rows, upTo: 28)
        // 28 值 → 0.10;若被错误剔除 → 27 值:√(1.08/26)/2 = 0.10190493307301354
        let stateHalfWidth = try #require(state.bandHalfWidth)
        #expect(isApproximatelyEqual(stateHalfWidth, 0.10, tolerance: 1e-9))
    }

    @Test("labelOverrides 里的 EXOGENOUS 让本无标签的夜退出基线(R-8-4 事后改标)")
    func overrideExcludesRowFromBaseline() throws {
        // row 27 自身无标签、值 m+3;覆盖标签把它剔除 → SWC 0.15、mean 3.8(与 excludedLabelsLeaveBaseline 同一期望)
        let rows = fixtureB(row27: row(27, ln: Self.m + 3.0))
        let (state, _) = run(rows, upTo: 28, labelOverrides: [27: .exogenous])
        let stateHalfWidth = try #require(state.bandHalfWidth)
        #expect(isApproximatelyEqual(stateHalfWidth, 0.15, tolerance: 1e-9))
        let stateMean = try #require(state.baselineMean)
        #expect(isApproximatelyEqual(stateMean, 3.8, tolerance: 1e-9))
        // 对照:不传覆盖时同一行进窗 → 0.31941166153384176 / 3.907142857142857
        let (unfiltered, _) = run(rows, upTo: 28)
        let unfilteredHalfWidth = try #require(unfiltered.bandHalfWidth)
        #expect(isApproximatelyEqual(unfilteredHalfWidth, 0.31941166153384176, tolerance: 1e-9))
        let unfilteredMean = try #require(unfiltered.baselineMean)
        #expect(isApproximatelyEqual(unfilteredMean, 3.907142857142857, tolerance: 1e-9))
    }

    @Test("labelOverrides 里的 TRAINING(非排除标签)不剔除该夜:并集语义不会过度排除")
    func overrideWithNonExcludedLabelKeepsRow() throws {
        let rows = fixtureB(row27: row(27, ln: Self.m + 3.0))
        let (state, _) = run(rows, upTo: 28, labelOverrides: [27: .training])
        // 若实现把「有覆盖」当成「排除」→ 0.15;正确并集后 TRAINING 不在排除集 → 0.3194
        let stateHalfWidth = try #require(state.bandHalfWidth)
        #expect(isApproximatelyEqual(stateHalfWidth, 0.31941166153384176, tolerance: 1e-9))
        let stateMean = try #require(state.baselineMean)
        #expect(isApproximatelyEqual(stateMean, 3.907142857142857, tolerance: 1e-9))
    }

    @Test("建立窗有效夜 13 不建立;窗滚动到 rows[2..<30] 有 14 个有效夜才建立(第 30 天)")
    func establishmentRetriesWithSlidingWindow() throws {
        // row 0 有效(哨兵值 9.0,仅用于让「从 0 起算的增长窗」与「rows[t−28..<t] 滚动窗」产生可观察差异,审查发现 2);
        // rows 1...15 未打分(9.0 哨兵);rows 16...27 交替 +0.3/−0.3(6 对,均值精确 = m);
        // row 28 = m+0.3、row 29 = m−0.3(凑满第 7 对);row 30 = m 是当夜。
        var rows: [FeatureRow] = [row(0, ln: 9.0)]
        for i in 1...15 { rows.append(row(i, ln: 9.0, isScored: false)) }
        for i in 16...27 { rows.append(row(i, ln: i % 2 == 0 ? Self.m + 0.3 : Self.m - 0.3)) }
        rows.append(row(28, ln: Self.m + 0.3))
        rows.append(row(29, ln: Self.m - 0.3))
        rows.append(row(30, ln: Self.m))

        // 第 28 天:窗 rows[0..<28] 有效 13 个(row 0 + rows 16...27 的 12 个)→ 不建立。
        let (at28, _) = run(rows, upTo: 28)
        #expect(at28 == SWCState())

        // 第 29 天:滚动窗 rows[1..<29] 有效 13 个(rows 16...28)→ 仍不建立。
        // 若实现错误地从 0 起算(rows[0..<29]),row 0 的哨兵会被凑成 14 个 → 提前建立,被本断言拦住。
        let (at29, _) = run(rows, upTo: 29)
        #expect(at29 == SWCState())

        // 第 30 天:滚动窗 rows[2..<30] 有效 14 个(rows 16...29,7 对 ±0.3)→ 建立。
        let (at30, _) = run(rows, upTo: 30)
        #expect(at30.lastRecomputeDay == 30)
        let at30Mean = try #require(at30.baselineMean)
        #expect(isApproximatelyEqual(at30Mean, 3.8, tolerance: 1e-9))
        // 14 个值 = 7 对 ±0.3:sampleSD = √(14·0.09/13) = 0.31132471299766235 → SWC = 0.15566235649883117
        let at30HalfWidth = try #require(at30.bandHalfWidth)
        #expect(isApproximatelyEqual(at30HalfWidth, 0.15566235649883117, tolerance: 1e-9))
    }

    // MARK: - 重算（R-F1：建立之后每天以最近 28 行）

    @Test("建立之后每天重算:第 29 天就用 rows[1..<29] 重算,不含当夜;距上次只隔 1 天也重算,当日位置用新带(R-F1,取代每 28 天一次)")
    func recomputesEveryDayAfterEstablishment() throws {
        // rows[0..<28] = 夹具 A(δ = 0.3,mean 3.8、SD 0.2 → 带 3.8 ± 0.10),row 28 = 4.2,row 29 = 9.0(当夜哨兵)。
        var rows = fixtureA(delta: 0.30, today: 4.2)   // row 28 = 4.2
        rows.append(row(29, ln: 9.0))

        let (at28, _) = run(rows, upTo: 28)
        #expect(at28.lastRecomputeDay == 28)
        let at28Mean = try #require(at28.baselineMean)
        #expect(isApproximatelyEqual(at28Mean, 3.8, tolerance: 1e-9))

        let (at29, _) = run(rows, upTo: 29)
        #expect(at29.lastRecomputeDay == 29)
        // 窗 rows[1..<29]:去掉 row 0(3.8 + 0.3),加上 row 28(4.2)。28·3.8 − 4.1 + 4.2 = 106.5 → 106.5 / 28
        //(若错误含当夜 9.0 → 远高于 3.9;若还是旧带 → 3.8)。
        let at29Mean = try #require(at29.baselineMean)
        #expect(isApproximatelyEqual(at29Mean, 106.5 / 28, tolerance: 1e-9))

        // 当日位置用刚重算出的带:种子带 5.0 ± 0.1(上次重算在第 28 天)。7 日窗 rows[23...29] = 5 × 3.8 + 4.2 + 9.0 → 4.6:
        // 对新带(中心 3.8036)是 above,对种子带 [4.9, 5.1] 会是 below。
        var seeded = SWCState(bandHalfWidth: 0.1, baselineMean: 5.0, lastRecomputeDay: 28)
        let step = SWCBand.step(&seeded, rows: rows, at: 29)
        #expect(seeded.lastRecomputeDay == 29)
        let seededMean = try #require(seeded.baselineMean)
        #expect(isApproximatelyEqual(seededMean, 106.5 / 28, tolerance: 1e-9))
        let rolling = try #require(step.rolling7Mean)
        #expect(isApproximatelyEqual(rolling, 4.6, tolerance: 1e-9))
        #expect(step.position == .above)
    }

    @Test("重算窗是最近 28 行且不含当夜:第 88 天用 rows[60..<88];更早的行与当夜都不进")
    func recomputeWindowIsLast28Rows() throws {
        // rows 0...59 = 9.0(窗外哨兵),row 60 = 4.66,rows 61...87 = 4.1,row 88 = 9.0(当夜哨兵)。
        var rows = (0...59).map { row($0, ln: 9.0) }
        rows.append(row(60, ln: 4.66))
        for i in 61...87 { rows.append(row(i, ln: 4.1)) }
        rows.append(row(88, ln: 9.0))

        let seeded = SWCState(bandHalfWidth: 0.1, baselineMean: 3.8, lastRecomputeDay: 87)
        var state = seeded
        let step = SWCBand.step(&state, rows: rows, at: 88)
        #expect(state.lastRecomputeDay == 88)
        // 28 个值:27 × 4.1 + 4.66 → mean = 4.12;少取 row 60 → 4.1,多取 row 59 或 row 88 → ≥ 4.29
        let stateMean = try #require(state.baselineMean)
        #expect(isApproximatelyEqual(stateMean, 4.12, tolerance: 1e-9))
        // sampleSD = √((27·0.02² + 0.54²)/27) = 0.10583…,0.5·SD = 0.0529 < 0.06 → 下限
        let stateHalfWidth = try #require(state.bandHalfWidth)
        #expect(isApproximatelyEqual(stateHalfWidth, 0.06, tolerance: 1e-9))
        // rows 82...88 = 6 × 4.1 + 9.0 → 4.8 > 4.18 → .above
        let stepRolling = try #require(step.rolling7Mean)
        #expect(isApproximatelyEqual(stepRolling, 4.8, tolerance: 1e-9))
        #expect(step.position == .above)
    }

    @Test("重算窗有效夜不足 14:保留旧带、lastRecomputeDay 不变、位置仍用旧带;次日窗滑进第 14 个有效夜才重算")
    func failedRecomputeKeepsOldBandAndRetries() throws {
        // rows 0...14 未打分(9.0 哨兵),rows 15...28 有效 3.85。
        // 第 28 天窗 rows[0..<28] 有效 13 个(15...27)→ 不够;第 29 天窗 rows[1..<29] 有效 14 个(15...28)→ 够。
        var rows: [FeatureRow] = []
        for i in 0...14 { rows.append(row(i, ln: 9.0, isScored: false)) }
        for i in 15...28 { rows.append(row(i, ln: 3.85)) }

        let seeded = SWCState(bandHalfWidth: 0.1, baselineMean: 3.8, lastRecomputeDay: 27)
        var state = seeded
        let step28 = SWCBand.step(&state, rows: rows, at: 28)
        #expect(state == seeded)
        let step28Rolling = try #require(step28.rolling7Mean)
        #expect(isApproximatelyEqual(step28Rolling, 3.85, tolerance: 1e-9))
        #expect(step28.position == .within)   // 3.85 ∈ [3.7, 3.9]

        rows.append(row(29, ln: 3.85))
        let step29 = SWCBand.step(&state, rows: rows, at: 29)
        #expect(state.lastRecomputeDay == 29)
        // 14 个 3.85:mean = 3.85,sampleSD = 0 → 0.5·0 = 0 被下限抬到 0.06
        let stateMean = try #require(state.baselineMean)
        #expect(isApproximatelyEqual(stateMean, 3.85, tolerance: 1e-9))
        let stateHalfWidth = try #require(state.bandHalfWidth)
        #expect(isApproximatelyEqual(stateHalfWidth, 0.06, tolerance: 1e-9))
        #expect(step29.position == .within)
    }

    @Test("中心跟着最近 4 周走:−0.2 的阶跃之后 7 日均值先落到带下,约三周内回到带内;四周后稳定在带内(旧口径要等两次重算、七周以上)")
    func centerTracksLastFourWeeks() throws {
        // rows 0...59 在 3.8 ± 0.05 交替(SD ≈ 0.05 → 带宽取下限 0.06),第 60 夜起整体 −0.2。
        let rows = (0..<120).map { i in row(i, ln: (i % 2 == 0 ? 3.85 : 3.75) - (i >= 60 ? 0.2 : 0)) }
        let (_, steps) = run(rows, upTo: 119)
        // 阶跃后一周:7 日窗全是新水平,中心只吸收了 7/28 → 带下。
        #expect(steps[66].position == .below)
        // 阶跃后四周:28 行窗全是新水平,中心已跟上 → 带内。
        #expect(steps[88...].allSatisfy { $0.position == .within })
        // 落在带下的天数有限:中心每天吸收 1/28 的新水平,约 20 夜后 7 日均值回到下沿之上。旧口径(第 56、84、112 天以 60 日窗重算)
        // 第 84 天的中心还有 40% 是旧水平,要到第 112 天才跟上,带下会待五十来夜。
        let below = steps[60...].filter { $0.position == .below }.count
        #expect(below > 7 && below <= 25)
    }

    // MARK: - 位置与 7 日窗

    @Test("位置:> 上沿为 above,< 下沿为 below,恰在边界为 within(用二进制精确值)")
    func positionBoundaries() {
        // 带 [3.875, 4.125] = 4.0 ± 0.125,全是二进小数,边界比较不受舍入影响。
        let cases: [(value: Double, expected: BandPosition)] = [
            (4.1875, .above), (4.125, .within), (4.0, .within), (3.875, .within), (3.8125, .below),
        ]
        for (value, expected) in cases {
            // rows 0...53 = 9.0(窗外哨兵;窗多取一格均值就被拉到 4.6 以上),rows 54...60 = value
            var rows = sentinelBase()
            for i in 54...60 { rows.append(row(i, ln: value)) }
            var state = SWCState(bandHalfWidth: 0.125, baselineMean: 4.0, lastRecomputeDay: 59)
            let step = SWCBand.step(&state, rows: rows, at: 60)
            // 7 个相同的二进小数求和再除 7 精确等于自身
            #expect(step.rolling7Mean == value, "rolling7 = \(value)")
            #expect(step.position == expected, "rolling7 = \(value)")
        }
    }

    @Test("第 56 天前 7 日窗需 ≥5 个有效夜:4 个 → .unavailable,5 个 → 有位置;已打分但无观测的夜不计入有效夜数")
    func earlyPhaseNeedsFiveValidNights() throws {
        let seeded = SWCState(bandHalfWidth: 0.125, baselineMean: 3.875, lastRecomputeDay: 40)   // 55 − 40 < 28
        var four = seeded
        let stepFour = SWCBand.step(&four, rows: residueRows(count: 57, validResidues: [0, 1, 2, 3]), at: 55)
        #expect(stepFour.position == .unavailable)
        #expect(stepFour.rolling7Mean == nil)

        var five = seeded
        let stepFive = SWCBand.step(&five, rows: residueRows(count: 57, validResidues: [0, 1, 2, 3, 4]), at: 55)
        #expect(stepFive.position == .within)   // 3.85 ∈ [3.75, 4.0]
        let stepFiveRolling = try #require(stepFive.rolling7Mean)
        #expect(isApproximatelyEqual(stepFiveRolling, 3.85, tolerance: 1e-9))

        // 审查发现 7:53 % 7 == 4,本是窗内第 5 个有效夜。把它改成已打分但无观测(lnRMSSD == nil)——
        // 若实现按「isScored 且标签合格」计数而不看 compactMap 后的非 nil 值,这里会误判 5 个有效夜给出位置。
        var rows = residueRows(count: 57, validResidues: [0, 1, 2, 3, 4])
        rows[53] = row(53, ln: nil)
        var nilObs = seeded
        let stepNil = SWCBand.step(&nilObs, rows: rows, at: 55)
        #expect(stepNil.position == .unavailable)
        #expect(stepNil.rolling7Mean == nil)
    }

    @Test("第 56 天起同样的 4 个有效夜数据有位置;3 个够,2 个 → .unavailable")
    func laterPhaseNeedsThreeValidNights() throws {
        let seeded = SWCState(bandHalfWidth: 0.125, baselineMean: 3.875, lastRecomputeDay: 40)   // 56 − 40 < 28
        // 与上一条同一个夹具(validResidues [0,1,2,3]),只是 t 从 55 变成 56
        var four = seeded
        let stepFour = SWCBand.step(&four, rows: residueRows(count: 57, validResidues: [0, 1, 2, 3]), at: 56)
        #expect(stepFour.position == .within)
        let stepFourRolling = try #require(stepFour.rolling7Mean)
        #expect(isApproximatelyEqual(stepFourRolling, 3.85, tolerance: 1e-9))

        var three = seeded
        let stepThree = SWCBand.step(&three, rows: residueRows(count: 57, validResidues: [0, 1, 2]), at: 56)
        #expect(stepThree.position == .within)

        var two = seeded
        let stepTwo = SWCBand.step(&two, rows: residueRows(count: 57, validResidues: [0, 1]), at: 56)
        #expect(stepTwo.position == .unavailable)
        #expect(stepTwo.rolling7Mean == nil)
    }

    @Test("7 日窗内带 EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE 的夜既不计入均值也不计有效夜",
          arguments: [ContextLabel.exogenous, .travel, .transientImmune])
    func excludedLabelsLeaveRollingWindow(label: ContextLabel) throws {
        let seeded = SWCState(bandHalfWidth: 0.125, baselineMean: 4.0, lastRecomputeDay: 59)
        // rows 54...56 带标签、值 9.0;rows 57...60 = 3.9(4 个有效夜 ≥ 3)。若纳入 → 均值 6.09 → .above
        var rows = sentinelBase()
        for i in 54...56 { rows.append(row(i, ln: 9.0, labels: [label])) }
        for i in 57...60 { rows.append(row(i, ln: 3.9)) }
        var state = seeded
        let step = SWCBand.step(&state, rows: rows, at: 60)
        let stepRolling = try #require(step.rolling7Mean)
        #expect(isApproximatelyEqual(stepRolling, 3.9, tolerance: 1e-9))
        #expect(step.position == .within)

        // rows 54...58 带标签(5 个)、rows 59...60 = 3.9(只有 2 个有效夜):若带标签的夜被算作有效 → 7 ≥ 3 会给出位置
        var sparse = sentinelBase()
        for i in 54...58 { sparse.append(row(i, ln: 9.0, labels: [label])) }
        for i in 59...60 { sparse.append(row(i, ln: 3.9)) }
        var sparseState = seeded
        let sparseStep = SWCBand.step(&sparseState, rows: sparse, at: 60)
        #expect(sparseStep.position == .unavailable)
        #expect(sparseStep.rolling7Mean == nil)
    }

    @Test("校准夜不进 SWC 的 7 日均值：user_calibrating 的夜既不计入均值也不计有效夜（规格 5.7，阶段 3 Task 2）")
    func calibratingNightsLeaveRollingWindow() throws {
        let seeded = SWCState(bandHalfWidth: 0.125, baselineMean: 4.0, lastRecomputeDay: 59)
        // rows 54...56 校准夜、值 9.0;rows 57...60 = 3.9(4 个有效夜 ≥ 3)。若按 isScored 纳入 → 均值 6.09 → .above
        var rows = sentinelBase()
        for i in 54...56 { rows.append(row(i, ln: 9.0, isCalibrating: true)) }
        for i in 57...60 { rows.append(row(i, ln: 3.9)) }
        var state = seeded
        let step = SWCBand.step(&state, rows: rows, at: 60)
        let stepRolling = try #require(step.rolling7Mean)
        #expect(isApproximatelyEqual(stepRolling, 3.9, tolerance: 1e-9))
        #expect(step.position == .within)

        // 有效夜数少一:rows 54...58 校准(5 个)、rows 59...60 = 3.9(只有 2 个有效夜 < 3)→ 不可用
        var sparse = sentinelBase()
        for i in 54...58 { sparse.append(row(i, ln: 9.0, isCalibrating: true)) }
        for i in 59...60 { sparse.append(row(i, ln: 3.9)) }
        var sparseState = seeded
        let sparseStep = SWCBand.step(&sparseState, rows: sparse, at: 60)
        #expect(sparseStep.position == .unavailable)
        #expect(sparseStep.rolling7Mean == nil)
    }

    @Test("校准夜不进 SWC 的建立窗:28 夜里 15 夜校准 → 有效 13 < 14 不建立;14 夜校准 → 用剩余 14 夜建立")
    func calibratingNightsLeaveEstablishmentWindow() throws {
        // 夹具 A(δ = 0.30):rows 0..<12 交替 ±0.3、12..<28 = m。把 12..<27 的 15 夜标成校准 → 剩 13 夜 → 不建立
        var rows = fixtureA(delta: 0.30, today: Self.m)
        for i in 12..<27 { rows[i] = row(i, ln: Self.m, isCalibrating: true) }
        var state = SWCState()
        _ = SWCBand.step(&state, rows: rows, at: 28)
        #expect(state.bandHalfWidth == nil)

        // 只标 12..<26 的 14 夜 → 剩 14 夜(12 个 ±0.3 + 2 个 m):mean = m,sampleSD = √(12·0.09/13) → SWC = 0.5·SD
        var fourteen = fixtureA(delta: 0.30, today: Self.m)
        for i in 12..<26 { fourteen[i] = row(i, ln: Self.m, isCalibrating: true) }
        var fourteenState = SWCState()
        _ = SWCBand.step(&fourteenState, rows: fourteen, at: 28)
        let halfWidth = try #require(fourteenState.bandHalfWidth)
        // 容差 1e-9:0.5 × √(1.08/13) = 0.14411… 与全 28 夜的 0.10 不同,证明校准夜确实被剔除而不是当作 m 计入
        #expect(isApproximatelyEqual(halfWidth, 0.5 * (12 * 0.09 / 13).squareRoot(), tolerance: 1e-9))
    }

    @Test("TRAINING 夜照常计入 7 日均值")
    func trainingStaysInRollingWindow() throws {
        // rows 54...56 TRAINING 值 4.5,rows 57...60 = 3.9:均值 (3·4.5 + 4·3.9)/7 = 4.1571… > 4.125 → .above;
        // 若被错误剔除 → 3.9 → .within
        var rows = sentinelBase()
        for i in 54...56 { rows.append(row(i, ln: 4.5, labels: [.training])) }
        for i in 57...60 { rows.append(row(i, ln: 3.9)) }
        var state = SWCState(bandHalfWidth: 0.125, baselineMean: 4.0, lastRecomputeDay: 59)
        let step = SWCBand.step(&state, rows: rows, at: 60)
        let stepRolling = try #require(step.rolling7Mean)
        #expect(isApproximatelyEqual(stepRolling, 4.1571428571428575, tolerance: 1e-9))
        #expect(step.position == .above)
    }

    @Test("labelOverrides 对当夜也生效:当夜被覆盖成 EXOGENOUS 时不进 7 日均值(急性层 R1 判定夜)")
    func overrideOnTonightLeavesRollingWindow() throws {
        // rows 54...59 = 3.9(6 个有效夜),row 60 = 9.0 无标签。
        // 不覆盖:(6·3.9 + 9)/7 = 4.628571… → .above;覆盖 [60: .exogenous]:6 个 3.9 → 3.9 → .within
        var rows = sentinelBase()
        for i in 54...59 { rows.append(row(i, ln: 3.9)) }
        rows.append(row(60, ln: 9.0))
        let seeded = SWCState(bandHalfWidth: 0.125, baselineMean: 4.0, lastRecomputeDay: 59)

        var plain = seeded
        let plainStep = SWCBand.step(&plain, rows: rows, at: 60)
        let plainStepRolling = try #require(plainStep.rolling7Mean)
        #expect(isApproximatelyEqual(plainStepRolling, 4.628571428571428, tolerance: 1e-9))
        #expect(plainStep.position == .above)

        var overridden = seeded
        let overriddenStep = SWCBand.step(&overridden, rows: rows, at: 60, labelOverrides: [60: .exogenous])
        let overriddenStepRolling = try #require(overriddenStep.rolling7Mean)
        #expect(isApproximatelyEqual(overriddenStepRolling, 3.9, tolerance: 1e-9))
        #expect(overriddenStep.position == .within)
    }

    // MARK: - Kiviniemi 日级触发

    @Test("Kiviniemi:单夜 < 10 日均值 − 1 样本 SD 触发;与带是否建立无关")
    func singleNightBelowMeanMinusSD() {
        // 窗 5 × 3.7 + 5 × 3.9(rows 2..<12,不含当夜):mean 3.8,sampleSD = √(0.1/9) = 0.105409…,阈值 3.694590…
        // 四种错法的阈值:总体 SD(分母 10)→ 3.7;9 日窗(丢掉 row 2 的 3.7)→ 3.7057;
        // 11 日窗(多取 row 1 = 9.0)→ 2.7017;含当夜的 10 日窗 rows[3...12] → 3.6933(当夜 3.694 时)。
        // 3.694 只在「样本 SD、不含当夜的 10 日窗」下触发(11 日窗与含当夜窗都不触发);
        // 3.695 在样本 SD 下不触发,在总体 SD 或 9 日窗下会触发。两条断言合起来把四种错法都拦住。
        var state = SWCState()
        let triggered = SWCBand.step(&state, rows: kiviniemiRows(window: Self.alternatingWindow, todayValue: 3.694), at: 12)
        #expect(triggered.kiviniemiDailyTrigger)
        #expect(triggered.position == .unavailable)   // t = 12 < 28,带未建立
        #expect(state == SWCState())

        let notTriggered = SWCBand.step(&state, rows: kiviniemiRows(window: Self.alternatingWindow, todayValue: 3.695), at: 12)
        #expect(!notTriggered.kiviniemiDailyTrigger)
    }

    @Test("Kiviniemi:均值分支恰在边界不触发(严格小于,二进小数钉死边界,审查发现 5)")
    func meanBranchBoundaryIsStrict() {
        // 窗 rows 2...6 = [2.0, 2.0, 6.0, 6.0, 4.0]:mean = 4.0,偏差平方和 16,sampleSD = √(16/4) = 2.0,阈值 = 2.0。
        // rows 7...11 未打分:使下降分支因 row 11(t−1)无效而 false,只考察均值分支。
        var rows = kiviniemiRows(window: [2.0, 2.0, 6.0, 6.0, 4.0, 9, 9, 9, 9, 9], todayValue: 2.0)
        for i in 7...11 { rows[i] = row(i, ln: 9.0, isScored: false) }
        var state = SWCState()
        #expect(!SWCBand.step(&state, rows: rows, at: 12).kiviniemiDailyTrigger)   // 恰在边界:2.0 < 2.0 为假

        rows[12] = row(12, ln: 1.9)
        #expect(SWCBand.step(&state, rows: rows, at: 12).kiviniemiDailyTrigger)   // 1.9 < 2.0 触发
    }

    @Test("Kiviniemi:连续 2 天下降触发;只降一天、或持平不触发")
    func consecutiveDecline() {
        var state = SWCState()
        // row 10 = 3.9、row 11 = 3.85、当夜 3.8:3.8 > 阈值 3.7149 均值分支不触发;3.8 < 3.85 < 3.9 → 下降分支触发
        let declining = SWCBand.step(&state, rows: kiviniemiRows(window: Self.decliningWindow, todayValue: 3.8), at: 12)
        #expect(declining.kiviniemiDailyTrigger)

        // row 10 = 3.85、row 11 = 3.9:3.8 < 3.9 但 3.9 > 3.85,只降一天 → 不触发(窗的多重集不变,均值分支同样不触发)
        let oneDip: [Double] = [3.7, 3.9, 3.7, 3.9, 3.7, 3.9, 3.7, 3.9, 3.85, 3.9]
        let single = SWCBand.step(&state, rows: kiviniemiRows(window: oneDip, todayValue: 3.8), at: 12)
        #expect(!single.kiviniemiDailyTrigger)

        // 当夜 3.85 = 前夜 3.85:持平不算下降
        let flat = SWCBand.step(&state, rows: kiviniemiRows(window: Self.decliningWindow, todayValue: 3.85), at: 12)
        #expect(!flat.kiviniemiDailyTrigger)
    }

    @Test("Kiviniemi:连续下降链里有无效夜(TRAVEL)则不触发——按下标严格,不跳过无效夜找最近有效夜(审查发现 3)")
    func declineChainBrokenByInvalidNight() {
        var rows = kiviniemiRows(window: Self.brokenChainWindow, todayValue: 3.8)
        rows[11] = row(11, ln: 3.85, labels: [.travel])   // 值不变,只是不再有效
        // 剔除 row 11 后窗剩 9 个有效值:mean = 34.35/9 = 3.81667,sampleSD = √(0.1/8) = 0.111803,
        // 阈值 3.704863 < 3.8 → 均值分支不触发;下降分支:row 11(t−1)无效 → 按下标严格应为 false;
        // 若实现跳过无效夜取 row 10(3.9)、row 9(3.95):3.8 < 3.9 < 3.95 → 会误判 true,被本测试拦住。
        var state = SWCState()
        #expect(!SWCBand.step(&state, rows: rows, at: 12).kiviniemiDailyTrigger)
    }

    @Test("Kiviniemi:10 日窗历史夜带 EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE 标签不计入均值分支的有效夜(审查发现 6)",
          arguments: [ContextLabel.exogenous, .travel, .transientImmune])
    func windowNeedsFiveValidNights(label: ContextLabel) {
        // rows 2...5 有效(4 个:3.8,3.9,3.8,3.9);rows 6...8 已打分但带排除标签(值 9.0,剔除后不计入);
        // rows 9...11 未打分。剔除标签夜后仍只有 4 个有效夜 < 5 → 均值分支不触发(即使当夜 2.0 远低于任何阈值);
        // 若实现忘记检查标签、只看 isScored:7 个值 [3.8,3.9,3.8,3.9,9,9,9] mean 6.06、sampleSD ≈2.75、
        // 阈值 ≈3.30 → 2.0 会触发,被本测试拦住。
        var rows = kiviniemiRows(window: [3.8, 3.9, 3.8, 3.9, 9.0, 9.0, 9.0, 9.0, 9.0, 9.0], todayValue: 2.0)
        for i in 6...8 { rows[i] = row(i, ln: 9.0, labels: [label]) }
        for i in 9...11 { rows[i] = row(i, ln: 9.0, isScored: false) }
        var state = SWCState()
        #expect(!SWCBand.step(&state, rows: rows, at: 12).kiviniemiDailyTrigger)

        // 补第 5 个有效夜(不带标签):[3.8, 3.9, 3.8, 3.9, 3.8] mean 3.84、阈值 3.7852… → 2.0 触发
        rows[6] = row(6, ln: 3.8)
        #expect(SWCBand.step(&state, rows: rows, at: 12).kiviniemiDailyTrigger)
    }

    @Test("Kiviniemi:下降分支不受 10 日窗有效夜数影响——窗内只有 4 个有效夜但三夜严格递减仍触发")
    func declineBranchIndependentOfWindowCount() {
        // rows 2、3 有效(3.8、3.9),rows 4...9 未打分,row 10 = 3.95、row 11 = 3.9、当夜 3.85。
        // 10 日窗有效 4 个 < 5 → 均值分支 false(即使算:mean 3.8875、阈值 3.8246 < 3.85 也不触发);
        // 3.85 < 3.9 < 3.95 → 下降分支 true。若实现把整个触发都门在 5 夜上,这里会得到 false。
        var rows = kiviniemiRows(window: [3.8, 3.9, 9.0, 9.0, 9.0, 9.0, 9.0, 9.0, 3.95, 3.9], todayValue: 3.85)
        for i in 4...9 { rows[i] = row(i, ln: 9.0, isScored: false) }
        var state = SWCState()
        let step = SWCBand.step(&state, rows: rows, at: 12)
        #expect(step.kiviniemiDailyTrigger)
        #expect(step.rolling7Mean == nil)   // rows 6...12 只有 3 个有效夜 < 5(t < 56)
    }

    @Test("Kiviniemi:当夜带排除标签或未打分则不触发",
          arguments: [ContextLabel.exogenous, .travel, .transientImmune])
    func invalidTonightNeverTriggers(label: ContextLabel) {
        var state = SWCState()
        var rows = kiviniemiRows(window: Self.alternatingWindow, todayValue: 2.0)
        rows[12] = row(12, ln: 2.0, labels: [label])
        #expect(!SWCBand.step(&state, rows: rows, at: 12).kiviniemiDailyTrigger)

        rows[12] = row(12, ln: 2.0, isScored: false)
        #expect(!SWCBand.step(&state, rows: rows, at: 12).kiviniemiDailyTrigger)
    }

    @Test("Kiviniemi:当夜经 labelOverrides 覆盖成 EXOGENOUS 时不触发(同一数据不覆盖则触发)")
    func overrideOnTonightSilencesKiviniemi() {
        var state = SWCState()
        let rows = kiviniemiRows(window: Self.alternatingWindow, todayValue: 2.0)   // 当夜无标签、远低于阈值
        #expect(SWCBand.step(&state, rows: rows, at: 12).kiviniemiDailyTrigger)
        #expect(!SWCBand.step(&state, rows: rows, at: 12, labelOverrides: [12: .exogenous]).kiviniemiDailyTrigger)
        // 覆盖别的行不影响当夜:row 0 是哨兵、不在 10 日窗里
        #expect(SWCBand.step(&state, rows: rows, at: 12, labelOverrides: [0: .exogenous]).kiviniemiDailyTrigger)
    }

    // MARK: - 回放确定性与 Codable

    @Test("回放确定性:同一序列跑两次状态与输出逐位相同;状态 Codable 往返相等")
    func replayIsDeterministicAndStateRoundTrips() throws {
        let rows = syntheticRows(count: 84)
        let first = run(rows, upTo: 83)
        let second = run(rows, upTo: 83)
        #expect(first.state == second.state)
        #expect(first.steps == second.steps)
        #expect(first.steps.count == 84)
        // 第 28 天建立(rows[0..<28] 有效 23 夜),此后每天以最近 28 行重算(R-F1),最后一次就是第 83 天
        #expect(first.state.lastRecomputeDay == 83)
        #expect(first.state.bandHalfWidth != nil)
        // 序列有起伏:既有触发也有非 unavailable 的位置,往返测试不是在比较空状态
        #expect(first.steps.contains { $0.kiviniemiDailyTrigger })
        #expect(first.steps.contains { $0.position != .unavailable })

        let data = try JSONEncoder().encode(first.state)
        let decoded = try JSONDecoder().decode(SWCState.self, from: data)
        #expect(decoded == first.state)
    }

    @Test("SWCState 的 JSON 键名固定(快照布局):全 nil 与全非 nil 都能往返")
    func stateJSONLayout() throws {
        let empty = SWCState()
        let emptyData = try JSONEncoder().encode(empty)
        let decodedEmpty = try JSONDecoder().decode(SWCState.self, from: emptyData)
        #expect(decodedEmpty == empty)

        let json = #"{"bandHalfWidth":0.1,"baselineMean":3.8,"lastRecomputeDay":28}"#
        let decoded = try JSONDecoder().decode(SWCState.self, from: Data(json.utf8))
        #expect(decoded == SWCState(bandHalfWidth: 0.1, baselineMean: 3.8, lastRecomputeDay: 28))
    }
}
