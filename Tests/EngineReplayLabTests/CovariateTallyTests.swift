import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

/// 阶段 7 Task 14（裁定 R-P7-23）的 AF 表：协变量缺列的夜与 ln rMSSD / 睡眠 RHR 入滤波的夜。
@Suite("AF 表：协变量缺失的高斯边缘化（阶段 7 Task 14）")
struct CovariateTallyTests {

    private func day(_ row: Int, missing: [Int]?, hrv: Bool, rhr: Bool) -> DayTrace {
        let base = TraceFixtures.day(row)
        return DayTrace(
            row: base.row, night: base.night, isScored: true, daytimeSpan: 1, layers: base.layers, labels: [],
            acute: .none, isYellow: false, cusumStatistic: 0, cusumIsRed: false, cusumResidual: 0,
            rhr: nil, rhrMedian: nil, rhrMAD: nil, respiratoryZ: nil, skinTempZ: nil, threshold: 4, hasContextLabel: false,
            resetBeforeStep: false, kiviniemiTrigger: false, band: .within, longTermFindings: [], behaviorFindings: [],
            calibration: nil, activePhi: nil, missingCovariateColumns: missing, lnRMSSDUpdated: hrv, rhrUpdated: rhr
        )
    }

    @Test("计数：未建立、缺列（按列）、入滤波与其中边缘化才入的；2.11.0 口径 = 现在 − 边缘化后才入的；可相加")
    func countsAndLegacyUpdates() {
        let trace = TraceFixtures.trace([
            day(0, missing: nil, hrv: false, rhr: false),       // 冷启动：未建立
            day(1, missing: [], hrv: true, rhr: true),
            day(2, missing: [0], hrv: true, rhr: true),         // 占位行之后一夜：缺 strain，边缘化后入
            day(3, missing: [1, 2], hrv: false, rhr: false),    // 占位行：缺 TST 与入睡，没有观测
            day(4, missing: [2], hrv: true, rhr: false),        // 缺入睡；RHR 当夜 EXOGENOUS 置空
            day(5, missing: [], hrv: false, rhr: true),
        ])
        let tally = CovariateTally(trace: trace)
        #expect(tally.engineDays == 6 && tally.unestablishedDays == 1 && tally.marginalizedDays == 3)
        #expect(tally.missingStrainDays == 1 && tally.missingSleepDays == 1 && tally.missingOnsetDays == 2)
        #expect(tally.hrvUpdates == 3 && tally.hrvMarginalizedUpdates == 2 && tally.hrvUpdatesBefore == 1)
        #expect(tally.rhrUpdates == 3 && tally.rhrMarginalizedUpdates == 1 && tally.rhrUpdatesBefore == 2)
        #expect(tally.hrvGain == 2 && tally.rhrGain == 0.5)
        let doubled = tally + tally
        #expect(doubled.engineDays == 12 && doubled.hrvMarginalizedUpdates == 4 && doubled.hrvGain == 2)
        #expect(CovariateTally().hrvGain == nil)
    }

    @Test("回放轨迹记的协变量状态与引擎一致：缺列夜 = 引擎记 regressors.marginalized 的夜，入滤波 = 有标准化创新；缩小版里真有边缘化才入的夜")
    func userReplayRecordsCovariateStateLikeTheEngine() {
        // 男性用户：没有逐日锚点，最后一天的行就是引擎每天看到的行，全量重放与逐日轨迹逐夜可比。
        let users = (0..<12).map { SyntheticUser.generate(populationSeed: 20_260_923, userIndex: $0, dayRange: 400...400) }
        guard let user = users.first(where: { $0.traits.cohort == .male }) else {
            Issue.record("前 12 个用户里没有男性")
            return
        }
        var memo = CalibrationMemo()
        let trace = UserReplay.run(user: user, scenario: .null, effects: [], calibrationSimulations: 200, memo: &memo)
        let full = EngineRunner.replay(
            rows: trace.rows, profile: user.profile,
            seed: ReplaySeed.derive(population: user.traits.populationSeed, user: user.traits.userIndex, stream: .engine),
            calibrationSimulations: 200
        )
        for (day, output) in zip(trace.days, full.outputs) {
            let marginalized = output.degradations.contains { $0.key == "regressors.marginalized" }
            let unestablished = output.degradations.contains { $0.key == "regressors.missing" }
            #expect((day.missingCovariateColumns == nil) == unestablished, "第 \(day.row) 行")
            #expect((day.missingCovariateColumns?.isEmpty == false) == marginalized, "第 \(day.row) 行")
            #expect(day.lnRMSSDUpdated == (output.features[.lnRMSSD]?.standardizedInnovation != nil), "第 \(day.row) 行")
            #expect(day.rhrUpdated == (output.features[.sleepRHR]?.standardizedInnovation != nil), "第 \(day.row) 行")
        }
        let tally = CovariateTally(trace: trace)
        #expect(tally.hrvMarginalizedUpdates > 0 && tally.rhrMarginalizedUpdates > 0)
    }
}
