import Foundation
import Testing
@testable import Experiment

@Suite("中心化回归（规格 9.3 点估计；阶段 4 计划 Task 9「模型」）")
struct CenteredRegressionTests {
    typealias Column = DesignColumn

    /// 确定性的合成行：处理列 ±0.5、交互、首段指示、carry、ȳprev、坡度、休息日都有变化；每 3 行同日、每 4 日空一日。
    static func syntheticRows(count: Int, seed: UInt64) -> [AnalysisRow] {
        var rng = SimulationRNG(seed: seed)
        return (0..<count).map { r in
            let k = r % 3
            return AnalysisRow(
                dayIndex: (r / 3) + (r / 12),
                outcome: 0,
                walk: k == 0 ? 0 : (rng.uniform() < 0.5 ? 0.5 : -0.5),
                interval: rng.uniform() < 0.5 ? 0.5 : -0.5,
                isFirst: k == 0 ? 1 : 0,
                carryWalk: k <= 1 ? 0 : (rng.uniform() < 0.5 ? 0.5 : -0.5),
                carryInterval: k == 0 ? 0 : (rng.uniform() < 0.5 ? 0.5 : -0.5),
                previousOutcome: rng.gaussian(),
                tier: Double(rng.integer(below: 4)),
                restDay: rng.uniform() < 0.3 ? 1 : 0
            )
        }
    }

    static let truth: [Column: Double] = [
        .intercept: 3.1, .treatment(.walkLength): 0.4, .treatment(.readingInterval): -0.25, .interaction: 0.15,
        .isFirst: -0.3, .carry(.walkLength): 0.05, .carry(.readingInterval): -0.07, .previousOutcome: 0.2, .tier: -0.12, .restDay: 0.33,
    ]

    @Test("OLS 在无噪声合成数据上恢复已知系数")
    func recoversKnownCoefficients() throws {
        var rows = Self.syntheticRows(count: 90, seed: 7)
        for index in rows.indices {
            rows[index].outcome = ExperimentAnalyzer.unitColumns.reduce(0) { $0 + (Self.truth[$1] ?? 0) * rows[index].value($1) }
        }
        let fit = CenteredRegression.fit(rows: rows[...], columns: ExperimentAnalyzer.unitColumns, lag: 7)
        #expect(fit.status == .fitted)
        #expect(fit.dropped.isEmpty)
        #expect(fit.retained == ExperimentAnalyzer.unitColumns)
        for column in ExperimentAnalyzer.unitColumns {
            let coefficient = try #require(fit.coefficient(column))
            #expect(isApproximatelyEqual(coefficient.estimate, Self.truth[column] ?? .nan, tolerance: 1e-10), "\(column.name)")
            // 无噪声：残差 ≈ 0，协方差 ≈ 0（不是 NaN）。
            #expect(coefficient.variance.isFinite && abs(coefficient.variance) < 1e-20)
        }
        // 非零计数：走动列只在 k ≥ 1 的行非 0。
        #expect(fit.nonzeroCount(.treatment(.walkLength)) == 60)
        #expect(fit.nonzeroCount(.treatment(.readingInterval)) == 90)
        #expect(fit.nonzeroCount(.interaction) == 60)
    }

    @Test("零方差协变量列被确定性丢弃并记录")
    func dropsZeroVarianceColumns() throws {
        var rows = Self.syntheticRows(count: 60, seed: 11)
        var rng = SimulationRNG(seed: 12)
        for index in rows.indices {
            rows[index].restDay = 0            // 全是工作日
            rows[index].tier = 1               // 坡度档全缺失（取 1）
            rows[index].outcome = 3 + 0.5 * rows[index].walk + rng.gaussian()
        }
        let fit = CenteredRegression.fit(rows: rows[...], columns: ExperimentAnalyzer.unitColumns, lag: 7)
        #expect(fit.status == .fitted)
        #expect(fit.dropped == [.tier, .restDay])                         // 按固定列序
        #expect(!fit.retained.contains(.tier) && !fit.retained.contains(.restDay))
        #expect(fit.coefficient(.tier) == nil)
        #expect(try #require(fit.coefficient(.treatment(.walkLength))).estimate.isFinite)
        // 同一输入再拟合一次逐位相同。
        #expect(CenteredRegression.fit(rows: rows[...], columns: ExperimentAnalyzer.unitColumns, lag: 7) == fit)

        // 处理列零方差（间隔因子全部固定 → 列恒 0）：该列与交互列一起丢，该因子不出估计。
        for index in rows.indices {
            rows[index].interval = 0
        }
        let fixed = CenteredRegression.fit(rows: rows[...], columns: ExperimentAnalyzer.unitColumns, lag: 7)
        #expect(fixed.dropped == [.treatment(.readingInterval), .interaction, .tier, .restDay])
        #expect(fixed.coefficient(.treatment(.readingInterval)) == nil)
        #expect(fixed.nonzeroCount(.treatment(.readingInterval)) == 0)
        #expect(fixed.coefficient(.treatment(.walkLength)) != nil)
    }

    @Test("与前列线性相关（非零方差）的列按列序丢弃，不出 NaN")
    func dropsCollinearColumns() throws {
        var rows = Self.syntheticRows(count: 48, seed: 21)
        var rng = SimulationRNG(seed: 22)
        for index in rows.indices {
            rows[index].restDay = rows[index].isFirst          // 休息日恰好与首段指示相同（后列被丢）
            rows[index].outcome = 3 + rng.gaussian()
        }
        let fit = CenteredRegression.fit(rows: rows[...], columns: ExperimentAnalyzer.unitColumns, lag: 7)
        #expect(fit.status == .fitted)
        #expect(fit.dropped == [.restDay])
        for column in fit.retained {
            let coefficient = try #require(fit.coefficient(column))
            #expect(coefficient.estimate.isFinite && coefficient.variance.isFinite)
        }
    }

    @Test("样本不足（行数 ≤ 保留列数）返回 insufficientData，不出估计")
    func insufficientData() {
        let rows = Self.syntheticRows(count: 60, seed: 31)
        // n 行的设计秩 ≤ n：1 行只剩截距（q = 1 = n），2 行只剩截距与第一个有变化的列（q = 2 = n）——都没有残差自由度。
        for count in [1, 2] {
            let fit = CenteredRegression.fit(rows: rows.prefix(count), columns: ExperimentAnalyzer.unitColumns, lag: 7)
            #expect(fit.status == .insufficientData)
            #expect(fit.retained.count == count)
            #expect(fit.coefficients.isEmpty && fit.covariance.isEmpty)
            #expect(fit.coefficient(.intercept) == nil && fit.coefficient(.treatment(.readingInterval)) == nil)
            // 非零计数照样给（三态要显示 n/60）。
            #expect(fit.nonzeroCount(.treatment(.readingInterval)) == count)
        }
        // 一般地：保留列数 ≥ 行数 ⇔ insufficientData。
        for count in 3...14 {
            let fit = CenteredRegression.fit(rows: rows.prefix(count), columns: ExperimentAnalyzer.unitColumns, lag: 7)
            #expect((fit.status == .insufficientData) == (fit.retained.count >= count), "\(count) 行")
        }
        // 空行。
        let empty = CenteredRegression.fit(rows: rows.prefix(0), columns: ExperimentAnalyzer.unitColumns, lag: 7)
        #expect(empty.status == .insufficientData && empty.n == 0)
    }

    @Test("第一读段：W 系数只由 k ≥ 1 识别（k = 0 的结局整体平移只改 isFirst 的系数）")
    func firstReadingIdentifiedByIsFirst() throws {
        var rows = Self.syntheticRows(count: 90, seed: 41)
        var rng = SimulationRNG(seed: 42)
        for index in rows.indices {
            rows[index].outcome = 3 + 0.4 * rows[index].walk - 0.2 * rows[index].interval + rng.gaussian()
        }
        let base = CenteredRegression.fit(rows: rows[...], columns: ExperimentAnalyzer.unitColumns, lag: 7)
        var shifted = rows
        for index in shifted.indices where shifted[index].isFirst == 1 {
            #expect(shifted[index].walk == 0)
            shifted[index].outcome += 2
        }
        let moved = CenteredRegression.fit(rows: shifted[...], columns: ExperimentAnalyzer.unitColumns, lag: 7)
        for column in ExperimentAnalyzer.unitColumns {
            let before = try #require(base.coefficient(column)).estimate
            let after = try #require(moved.coefficient(column)).estimate
            let expected = column == .isFirst ? before + 2 : before
            #expect(isApproximatelyEqual(after, expected, tolerance: 1e-9), "\(column.name)")
        }
    }

    @Test("坡度档与臂独立的合成数据：g 含不含 tier 的主效应估计之差 < 1 个 SE")
    func tierDoesNotConfoundRandomizedArms() throws {
        // 坡度档对结局有强效应（每档 0.6），但臂的分配与它独立（p 固定、不看状态）：去掉 tier 只损精度，不改期望。
        var config = ExperimentSimulator.Configuration(seed: 0x7137)
        config.walkEffect = 0.3
        config.intervalEffect = 0.3
        config.tierEffect = 0.6
        config.outcome = .heartRate
        let simulation = ExperimentSimulator.run(config, outcomeUnits: 300)
        let rows = ExperimentAnalyzer.unitRows(ExperimentAnalyzer.prepare(simulation.inputs()), outcome: .heartRate)
        #expect(rows.count >= 300)
        let withTier = CenteredRegression.fit(rows: rows[...], columns: ExperimentAnalyzer.unitColumns, lag: 7)
        let withoutTier = CenteredRegression.fit(rows: rows[...], columns: ExperimentAnalyzer.unitColumns.filter { $0 != .tier }, lag: 7)
        let tierCoefficient = try #require(withTier.coefficient(.tier)).estimate
        #expect(tierCoefficient > 0.35)     // 数据里确有强坡度效应（真值 0.6；坡度按日取，有效样本约为日数）
        for factor in ExperimentFactor.allCases {
            let a = try #require(withTier.coefficient(.treatment(factor)))
            let b = try #require(withoutTier.coefficient(.treatment(factor)))
            #expect(abs(a.estimate - b.estimate) < a.variance.squareRoot(), "\(factor)")
        }
    }
}
