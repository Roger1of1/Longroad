import AgeEngine
import Foundation
import Testing
import VitalsCore
@testable import EngineReplayLab

/// SRI 通道（阶段 7 Task 1 的 U 表）：漏戴让现行周值偏低（审计复现：规律者漏 1 晚 ≈ 81、漏 2 晚 ≈ 62），换成年数偏老。
@Suite("SRITally：漏戴偏差复现与 U 表的箱")
struct SRITallyTests {

    private static let calendar = Calendar.deterministic(offset: 0)
    /// 2024-01-01（周一）的日序号；从它起排 70 夜，周更行落在 36 夜之后的每个周一。
    private static let firstDay = 19_723

    /// 规律者：每天 23:00 入睡、07:00 起床；`napEveryDay` 时每天 13:00–13:30 小睡（同一时刻，也是规律的）。
    private static func regularSleeper(nights: Int = 70, napEveryDay: Bool = false, unworn: Set<Int> = []) -> [SleepTruth] {
        (0..<nights).map { night in
            let day = firstDay + night
            let midnight = TimeInterval(day) * 86_400
            let onset = Date(timeIntervalSince1970: midnight + 23 * 3600)
            let end = Date(timeIntervalSince1970: midnight + 31 * 3600)
            let nap = napEveryDay ? [Date(timeIntervalSince1970: midnight + 37 * 3600)] : []
            return SleepTruth(night: night, dayNumber: day, onset: onset, end: end, napStarts: nap, worn: !unworn.contains(night))
        }
    }

    private static func rows(_ truth: [SleepTruth]) -> [SRIWeekRow] {
        SRITally.rows(
            truth: truth, observed: truth.filter(\.worn).flatMap(\.records), calendar: calendar, variant: .v330
        )
    }

    @Test("真值 SRI：每天同一时刻入睡起床（含小睡规律）→ 100")
    func regularTruthIsHundred() throws {
        for nap in [false, true] {
            let rows = Self.rows(Self.regularSleeper(napEveryDay: nap))
            #expect(!rows.isEmpty)
            for row in rows {
                #expect(row.truthWeekly == 100)
                #expect(row.observedWeekly == 100)
                #expect(row.truthSmoothed == SleepRegularityIndex.smoothed(weekly: [100, 100, 100, 100]))
            }
        }
    }

    /// 第一个周更行的最近一窗末日 E；窗 = E − 7 … E。
    private static func firstWindowEnd() throws -> Int {
        try #require(rows(regularSleeper()).first).weekEndingDayNumber
    }

    @Test("现行观测 SRI：规律者漏 1 晚的那一周 ≈ 81（审计复现，±1）")
    func oneMissedNightGivesEightyOne() throws {
        let end = try Self.firstWindowEnd()
        let missing = end - 4 - Self.firstDay
        let row = try #require(Self.rows(Self.regularSleeper(unworn: [missing])).first { $0.weekEndingDayNumber == end })
        #expect(row.truthWeekly == 100)
        #expect(row.unwornNightsInWeek == 1)
        let observed = try #require(row.observedWeekly)
        #expect(abs(observed - 81) <= 1, "观测 \(observed)")
    }

    @Test("现行观测 SRI：规律者漏 2 晚 ≈ 62（±1）")
    func twoMissedNightsGiveSixtyTwo() throws {
        let end = try Self.firstWindowEnd()
        let missing: Set<Int> = [end - 5 - Self.firstDay, end - 2 - Self.firstDay]
        let row = try #require(Self.rows(Self.regularSleeper(unworn: missing)).first { $0.weekEndingDayNumber == end })
        #expect(row.unwornNightsInWeek == 2)
        let observed = try #require(row.observedWeekly)
        #expect(abs(observed - 62) <= 1, "观测 \(observed)")
    }

    /// 两名合成用户（阶段 7 人群）的 U 表行（生产口径空跑）。
    private static let syntheticTally: SRITally = [0, 1].map { index in
        let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: index, dayRange: 500...500)
        return ReplayLab.sriTally(user: user, configuration: .smoke)
    }.reduce(SRITally(), +)

    @Test("U 表：漏戴率 0 的箱偏差 < 0.5（全戴着的窗，观测记录就是真值）")
    func zeroBinHasNoBias() throws {
        let rows = Self.syntheticTally.users.flatMap { $0 }
        let weekZero = rows.filter { SRITally.weekBin($0) == 0 }.compactMap(\.weeklyBias)
        let smoothZero = rows.filter { SRITally.smoothingBin($0) == 0 }.compactMap(\.smoothedBias)
        #expect(!weekZero.isEmpty && !smoothZero.isEmpty)
        #expect(abs(weekZero.reduce(0, +) / Double(weekZero.count)) < 0.5)
        #expect(abs(smoothZero.reduce(0, +) / Double(smoothZero.count)) < 0.5)
        // 漏戴的窗确实偏低（没戴的夜被算成清醒）。
        let missed = rows.filter { SRITally.weekBin($0) >= 1 }.compactMap(\.weeklyBias)
        #expect(!missed.isEmpty && missed.reduce(0, +) / Double(missed.count) < -2)
    }

    /// AgeEngine 3.8.0 gave sleep regularity the factor 0.8. The two rules of the U table are versions that had 0.5, and the table in
    /// docs/ was made with it: they keep it, so that the table can be made again.
    @Test("U 表：years at the factor both rules had, 0.5: +0.657626 (3.3.0) and +0.868147 (3.4.0 to 3.7.1) at an SRI of 70")
    func yearsKeepTheFactorOfTheirVersions() {
        #expect(abs(SRIVariant.v330.itemYears(smoothed: 70) - 0.657626) < 1e-6)
        #expect(abs(SRIVariant.coverageAware.itemYears(smoothed: 70) - 0.868147) < 1e-6)
    }

    @Test("U 表：年数偏差的符号与 SRI 偏差相反（SRI 偏低 → 偏老）")
    func yearsBiasOpposesSRIBias() {
        #expect(SRIVariant.v330.itemYears(smoothed: 70) > 0)
        #expect(SRIVariant.v330.itemYears(smoothed: 80) == 0)
        #expect(SRIVariant.v330.itemYears(smoothed: 90) < 0)
        #expect(SRIVariant.coverageAware.itemYears(smoothed: 70) > 0)
        #expect(SRIVariant.coverageAware.itemYears(smoothed: 81) == 0)
        #expect(SRIVariant.coverageAware.itemYears(smoothed: 90) < 0)
        var checked = 0
        for row in SRIVariant.allCases.flatMap({ Self.syntheticTally.users($0).flatMap { $0 } }) {
            guard let sri = row.smoothedBias, let years = row.yearsBias, abs(sri) > 1e-9 else { continue }
            // 截断 [60, 95] 两侧都在界外时年数差为 0，不算反例。
            if years != 0 { #expect((sri < 0) == (years > 0)) }
            checked += 1
        }
        #expect(checked > 0)
    }

    // MARK: - 阶段 7 Task 6：覆盖感知（AgeEngine 3.4.0）

    private static func coverageRows(_ truth: [SleepTruth]) -> [SRIWeekRow] {
        SRITally.rows(
            truth: truth, observed: truth.filter(\.worn).flatMap(\.records), calendar: calendar, variant: .coverageAware
        )
    }

    @Test("覆盖感知：规律者漏 1 晚、漏 2 晚（不相邻、剩 ≥ 4 对）的那一周仍是 100（现行 81 / 62）")
    func coverageAwareIgnoresMissedNights() throws {
        let end = try Self.firstWindowEnd()
        let one = try #require(Self.coverageRows(Self.regularSleeper(unworn: [end - 4 - Self.firstDay])).first { $0.weekEndingDayNumber == end })
        #expect(one.truthWeekly == 100 && one.observedWeekly == 100 && one.unwornNightsInWeek == 1)
        let two: Set<Int> = [end - 7 - Self.firstDay, end - 4 - Self.firstDay]
        let row = try #require(Self.coverageRows(Self.regularSleeper(unworn: two)).first { $0.weekEndingDayNumber == end })
        #expect(row.unwornNightsInWeek == 2 && row.observedWeekly == 100)
    }

    /// 缩小版人群（8 人 × 约 2.5 年，含作息不规律的大幅度注入）只跑 SRI 通道。
    private static let smokeTally = ReplayLab.runSRISequentially(.smoke)

    @Test("U 表：coverageAware 在各漏戴率箱 |偏差| < 1 分、5–10% 箱年数 |偏差| < 0.1 岁（实验室，缩小版）")
    func coverageAwareBiasBelowOnePoint() {
        let verdict = SRIPreregistration(tally: Self.smokeTally)
        #expect(verdict.smoothedBias.compactMap { $0 }.count >= 3, "\(verdict.smoothedBias)")
        #expect(verdict.biasPasses, "\(verdict.smoothedBias)")
        #expect(verdict.yearsPasses, "\(String(describing: verdict.yearsBias))")
        // 周值的箱也一样（1 夜、2 夜、≥ 3 夜）。
        let rows = Self.smokeTally.users(.coverageAware).flatMap { $0 }
        for bin in SRITally.weekBinTitles.indices {
            let biases = rows.filter { SRITally.weekBin($0) == bin }.compactMap(\.weeklyBias)
            guard !biases.isEmpty else { continue }
            #expect(abs(biases.reduce(0, +) / Double(biases.count)) < SRIPreregistration.maximumSmoothedBias, "周值箱 \(bin)")
        }
        // 现行在同一批人上漏戴的箱明显偏低（对照，说明缩小版的漏戴够多）。
        let legacy = SRIPreregistration(tally: Self.smokeTally, variant: .v330)
        #expect(!legacy.biasPasses)
    }

    @Test("U 表：注入作息不规律时 coverageAware 的 SRI 下降 ≥ 真值下降的 90%")
    func coverageAwareKeepsIrregularityResponse() throws {
        let verdict = SRIPreregistration(tally: Self.smokeTally)
        let response = try #require(verdict.irregularityResponse[.large])
        #expect(response >= SRIPreregistration.minimumIrregularityResponse, "\(response)")
        #expect(verdict.responsePasses)
    }

    @Test("SRI 通道（--sri-only）并行与串行逐位相同")
    func parallelEqualsSequential() async {
        let parallel = await ReplayLab.runSRI(.smoke)
        #expect(parallel == Self.smokeTally)
    }
}
