import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// 精神预报的记分卡（阶段 7 Task 26，裁定 R-P7-32、R-P7-F6）。
@Suite("ForecastScorecard：命中率、两个基线、Wilson 区间、样本外")
struct ForecastScorecardTests {

    /// 黄金日（8 h、07:00 起床）在初值下：10:00 晴、12:00 多云、22:00 雨（`GoldenExampleTests`）。第 `day` 天平移。
    static func label(day: Int, hour: Double, rating: Int) -> ForecastLabel {
        let base = GoldenDay.inputs()
        let shift = Double(day) * 86_400
        let inputs = ForecastInputs(
            episodes: base.episodes.map { SleepEpisode(start: $0.start.addingTimeInterval(shift), end: $0.end.addingTimeInterval(shift)) },
            wakeTime: base.wakeTime.addingTimeInterval(shift), habitualWakeSecondsOfDay: base.habitualWakeSecondsOfDay,
            lastWorkoutEnd: nil, timezoneOffset: base.timezoneOffset, usesSteadyStateStart: false
        )
        return ForecastLabel(outcome: .energy, referenceTime: GoldenDay.at(day: day, hour: hour), rating: rating, inputs: inputs)
    }

    static let now = GoldenDay.at(day: 60, hour: 0)

    @Test("记分卡三分档映射：1–2 低、3 中、4–5 高；雨 ↔ 低、多云 ↔ 中、晴 ↔ 高；1…5 之外不收")
    func bandMapping() {
        #expect([1, 2, 3, 4, 5].map { ForecastRatingBand(rating: $0) } == [.low, .low, .mid, .high, .high])
        #expect(ForecastRatingBand(rating: 0) == nil && ForecastRatingBand(rating: 6) == nil)
        #expect(ForecastRatingBand(weather: .rain) == .low)
        #expect(ForecastRatingBand(weather: .cloudy) == .mid)
        #expect(ForecastRatingBand(weather: .clear) == .high)
        // 参考时刻的天气档（初值）：10:00 晴、12:00 多云、22:00 雨。
        #expect(ForecastScorecard.forecastBand(Self.label(day: 0, hour: 10, rating: 3), parameters: .initial) == .high)
        #expect(ForecastScorecard.forecastBand(Self.label(day: 0, hour: 12, rating: 3), parameters: .initial) == .mid)
        #expect(ForecastScorecard.forecastBand(Self.label(day: 0, hour: 22, rating: 3), parameters: .initial) == .low)
        #expect(ForecastScorecard.forecastBand(Self.label(day: 0, hour: 6, rating: 3), parameters: .initial) == nil, "起床之前")
    }

    @Test("两个基线的命中率：同一批 n 条上，预报、恒报多云、照抄前一条各自的命中与配对比较")
    func baselinesOnTheSameLabels() throws {
        // 30 天，每天两条：10:00（晴）评 5、22:00（雨）评 1 → 预报全中；恒报多云全不中；照抄前一条全不中（高低交替）。
        var labels: [ForecastLabel] = []
        for day in 0..<15 {
            labels.append(Self.label(day: day, hour: 10, rating: 5))
            labels.append(Self.label(day: day, hour: 22, rating: 1))
        }
        let card = try #require(ForecastScorecard.evaluate(labels: labels, runs: [], now: Self.now))
        #expect(card.labels == 29, "第一条只作「前一条」")
        #expect(card.forecast.hits == 29 && card.forecast.rate == 1)
        #expect(card.alwaysCloudy.hits == 0 && card.persistence.hits == 0)
        #expect(card.versusAlwaysCloudy == .better && card.versusPersistence == .better)
        #expect(card.evaluatedAt == Self.now && card.sceneVersion == SceneEngine.version && card.parameters == .initial)

        // 另一批：12:00（多云）评 3，与 10:00（晴）评 4 交替；再每 3 天一条 22:00（雨）评 3（预报不中、恒报多云中）。
        var mixed: [ForecastLabel] = []
        for day in 0..<12 {
            mixed.append(Self.label(day: day, hour: 10, rating: 4))
            mixed.append(Self.label(day: day, hour: 12, rating: 3))
            if day % 3 == 0 { mixed.append(Self.label(day: day, hour: 22, rating: 3)) }
        }
        let mixedCard = try #require(ForecastScorecard.evaluate(labels: mixed, runs: [], now: Self.now))
        // 手算：按时刻排序 10(4) 12(3) [22(3)] 10(4) 12(3) …，共 28 条，评后 27 条。
        let ordered = mixed.sorted { $0.referenceTime < $1.referenceTime }
        var forecastHits = 0, cloudyHits = 0, persistenceHits = 0
        for index in 1..<ordered.count {
            let band = try #require(ForecastRatingBand(rating: ordered[index].rating))
            let hour = GoldenDay.hour(of: ordered[index].referenceTime).truncatingRemainder(dividingBy: 24)
            let forecast: ForecastRatingBand = hour == 10 ? .high : hour == 12 ? .mid : .low
            if forecast == band { forecastHits += 1 }
            if band == .mid { cloudyHits += 1 }
            if ForecastRatingBand(rating: ordered[index - 1].rating) == band { persistenceHits += 1 }
        }
        #expect(mixedCard.labels == 27)
        #expect(mixedCard.forecast.hits == forecastHits && mixedCard.alwaysCloudy.hits == cloudyHits && mixedCard.persistence.hits == persistenceHits)
        #expect(forecastHits == 23 && cloudyHits == 16 && persistenceHits == 4, "手算的前提：\(forecastHits) / \(cloudyHits) / \(persistenceHits)")
    }

    @Test("< 20 条不出记分卡：21 条有效（评 20 条）才出；窗外、起床前、评分越界的不算")
    func needsTwentyScoredLabels() throws {
        let twentyOne = (0..<21).map { Self.label(day: $0, hour: 10, rating: 5) }
        #expect(ForecastScorecard.evaluate(labels: Array(twentyOne.prefix(20)), runs: [], now: Self.now) == nil)
        #expect(try #require(ForecastScorecard.evaluate(labels: twentyOne, runs: [], now: Self.now)).labels == 20)
        // 20 条有效 + 窗外（早于截止 26 周）+ 起床前 + 未来（= 截止）+ 评分 0：仍不出。
        let windowStart = Self.now.addingTimeInterval(-26 * 7 * 86_400)
        let outside = Self.label(day: -130, hour: 10, rating: 5)
        #expect(outside.referenceTime < windowStart)
        let padded = Array(twentyOne.prefix(20)) + [
            outside,
            Self.label(day: 3, hour: 6, rating: 5),
            ForecastLabel(outcome: .energy, referenceTime: Self.now, rating: 5, inputs: twentyOne[0].inputs),
            Self.label(day: 4, hour: 10, rating: 0),
        ]
        #expect(ForecastScorecard.evaluate(labels: padded, runs: [], now: Self.now) == nil)
    }

    @Test("Wilson 95% 区间：10/20 → [0.299, 0.701]；0/20、20/20 的端点取解析值")
    func wilsonInterval() {
        let half = ForecastHitRate(hits: 10, total: 20)
        #expect(half.rate == 0.5)
        #expect(isApproximatelyEqual(half.interval95.lowerBound, 0.2993, tolerance: 1e-4))
        #expect(isApproximatelyEqual(half.interval95.upperBound, 0.7007, tolerance: 1e-4))
        let none = ForecastHitRate(hits: 0, total: 20)
        #expect(none.interval95.lowerBound == 0 && isApproximatelyEqual(none.interval95.upperBound, 0.1611, tolerance: 1e-4))
        let all = ForecastHitRate(hits: 20, total: 20)
        #expect(all.interval95.upperBound == 1 && isApproximatelyEqual(all.interval95.lowerBound, 0.8389, tolerance: 1e-4))
        #expect(ForecastHitRate.wilson(successes: 0, trials: 0, z: 1.96) == 0...1)
    }

    @Test("配对比较：精确 McNemar 的 p 与三种结论")
    func pairedComparison() {
        #expect(isApproximatelyEqual(ForecastBaselineComparison.exactMcNemarPValue(forecastOnly: 10, baselineOnly: 0), 2.0 / 1_024, tolerance: 1e-15))
        #expect(isApproximatelyEqual(ForecastBaselineComparison.exactMcNemarPValue(forecastOnly: 6, baselineOnly: 1), 0.125, tolerance: 1e-15))
        #expect(ForecastBaselineComparison.exactMcNemarPValue(forecastOnly: 5, baselineOnly: 5) == 1)
        #expect(ForecastBaselineComparison.exactMcNemarPValue(forecastOnly: 0, baselineOnly: 0) == 1)
        // 两千条上不下溢：正态近似 z = 100 / √1100 ≈ 3.02 → p ≈ 0.0026。
        let large = ForecastBaselineComparison.exactMcNemarPValue(forecastOnly: 600, baselineOnly: 500)
        #expect(large > 0.001 && large < 0.005)
        #expect(ForecastBaselineComparison.exactMcNemarPValue(forecastOnly: 1, baselineOnly: 6)
            == ForecastBaselineComparison.exactMcNemarPValue(forecastOnly: 6, baselineOnly: 1), "双侧对称")
        #expect(ForecastBaselineComparison.compare(forecastOnly: 10, baselineOnly: 0) == .better)
        #expect(ForecastBaselineComparison.compare(forecastOnly: 6, baselineOnly: 1) == .indistinguishable)
        #expect(ForecastBaselineComparison.compare(forecastOnly: 3, baselineOnly: 3) == .notBetter)
        #expect(ForecastBaselineComparison.compare(forecastOnly: 2, baselineOnly: 9) == .notBetter)
    }

    @Test("样本外：每条标签按它当时生效的参数评（校准运行记录的 ranAt 起用 to），不拿现在的参数回头套")
    func scoresWithParametersInForce() throws {
        // θ 0.27 下黄金日 16:30 已是雨（初值下是多云）。第 20 天 00:00 一次运行把 θ 挪到 0.27。
        var moved = ForecastParameters.initial
        moved.theta = 0.27
        let runAt = GoldenDay.at(day: 20, hour: 0)
        let run = ForecastCalibrationRun(ranAt: runAt, labels: 40, from: .initial, to: moved, rhoFrom: 0.1, rhoTo: 0.2)
        #expect(ForecastScorecard.parameters(at: runAt.addingTimeInterval(-1), runs: [run]) == .initial)
        #expect(ForecastScorecard.parameters(at: runAt, runs: [run]) == moved)
        let before = Self.label(day: 10, hour: 16.5, rating: 2)
        let after = Self.label(day: 30, hour: 16.5, rating: 2)
        #expect(ForecastScorecard.forecastBand(before, parameters: .initial) == .mid)
        #expect(ForecastScorecard.forecastBand(after, parameters: moved) == .low)

        // 21 条前 + 21 条后，都在 16:30 评 2（低）：运行之前的按初值（多云）不中，之后的按 θ 0.27（雨）中。
        let labels = (0..<20).map { Self.label(day: $0, hour: 16.5, rating: 2) } + (20..<45).map { Self.label(day: $0, hour: 16.5, rating: 2) }
        let card = try #require(ForecastScorecard.evaluate(labels: labels, runs: [run], now: Self.now))
        #expect(card.labels == 44)
        #expect(card.forecast.hits == 25, "只有 ranAt 之后的 25 条中")
        #expect(card.parameters == moved)
        // 对照：拿现在的参数回头套历史会多算 19 条（样本内，偏乐观）。
        let inSample = try #require(ForecastScorecard.evaluate(
            labels: labels, runs: [ForecastCalibrationRun(ranAt: .distantPast, labels: 40, from: .initial, to: moved, rhoFrom: nil, rhoTo: nil)],
            now: Self.now
        ))
        #expect(inSample.forecast.hits == 44)
    }

    @Test("确定性：同样的标签与运行记录两次逐位相同，与输入顺序无关；Codable 往返")
    func deterministicAndCodable() throws {
        var user = SyntheticForecastUser(truth: .initial, seed: 21)
        let labels = user.labels(days: 0..<40)
        var moved = ForecastParameters.initial
        moved.a12 = 0.10
        let runs = [
            ForecastCalibrationRun(ranAt: GoldenDay.at(day: 28, hour: 0), labels: 60, from: .initial, to: moved, rhoFrom: 0.2, rhoTo: 0.3),
            ForecastCalibrationRun(ranAt: GoldenDay.at(day: 14, hour: 0), labels: 30, from: .initial, to: .initial, rhoFrom: 0.2, rhoTo: 0.2),
        ]
        let now = GoldenDay.at(day: 40, hour: 0)
        let first = try #require(ForecastScorecard.evaluate(labels: labels, runs: runs, now: now))
        #expect(ForecastScorecard.evaluate(labels: labels.reversed(), runs: runs.reversed(), now: now) == first)
        #expect(ForecastScorecard.evaluate(labels: labels, runs: runs, now: now) == first)
        let data = try CanonicalJSON.encode(first)
        #expect(try CanonicalJSON.decode(ForecastScorecard.self, from: data) == first)
        #expect(try CanonicalJSON.encode(first) == data)
        #expect(ForecastScorecard.eventKind == "forecastScorecard")
        // 三种规则在同一 n 上。
        #expect(first.forecast.total == first.labels && first.alwaysCloudy.total == first.labels && first.persistence.total == first.labels)
    }

    @Test("LP2: cards from SceneEngine 3.7.0 on score energy only; the version compare is numeric; new cards are energy-only")
    func energyOnlySinceVersion() throws {
        var user = SyntheticForecastUser(truth: .initial, seed: 21)
        let card = try #require(ForecastScorecard.evaluate(labels: user.labels(days: 0..<40), runs: [], now: GoldenDay.at(day: 40, hour: 0)))
        #expect(card.sceneVersion == SceneEngine.version && card.scoresEnergyOnly)
        func scores(_ version: String) -> Bool {
            ForecastScorecard(
                evaluatedAt: card.evaluatedAt, sceneVersion: version, labels: card.labels, forecast: card.forecast,
                alwaysCloudy: card.alwaysCloudy, persistence: card.persistence,
                versusAlwaysCloudy: card.versusAlwaysCloudy, versusPersistence: card.versusPersistence, parameters: card.parameters
            ).scoresEnergyOnly
        }
        #expect(ForecastScorecard.energyOnlySinceVersion == "3.7.0")
        #expect(!scores("3.6.0") && !scores("3.6.9") && !scores("2.12.0"))
        #expect(scores("3.7.0") && scores("3.7.1") && scores("3.10.0") && scores("4.0.0"))
    }
}
