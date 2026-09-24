import Foundation
import Testing
@testable import Experiment

@Suite("按日聚合的 Newey–West（规格 9.3「Newey-West，滞后 7」）")
struct DayClusteredHACTests {

    // MARK: - 与 Python 独立实现对拍

    /// 12 行 × 3 列（截距、±0.5 的处理列、连续协变量），日序号含同日多条与空日；残差任取。
    static let hacDays = [0, 0, 1, 3, 3, 3, 4, 6, 7, 7, 9, 12]
    static let hacDesign: [[Double]] = {
        let x1 = [0.5, -0.5, 0.5, -0.5, 0.5, 0.5, -0.5, 0.5, -0.5, -0.5, 0.5, -0.5]
        let x2 = [1.2, 0.3, -0.7, 2.1, 0.0, 1.5, -1.1, 0.8, 0.4, -0.2, 1.9, -0.6]
        return (0..<12).map { [1, x1[$0], x2[$0]] }
    }()
    static let hacResiduals = [0.31, -0.42, 0.15, 0.88, -0.27, -0.05, 0.61, -0.73, 0.12, 0.44, -0.36, 0.09]

    /// 期望值：`python3 tools/experiment_analysis_reference.py` 的「DayClusteredHAC lag L」段（numpy 2.4.2）。Python 在补零的
    /// 完整日序列上按 Ω = Γ₀ + Σ_l (1 − l/(L+1))(Γ_l + Γ_l') 求、用 `numpy.linalg.inv` 求 (X'X)⁻¹，与 Swift 的「向前回看 + Cholesky」
    /// 是两套写法，按相对 1e-10（以矩阵最大元为尺度）对拍。
    @Test("HAC 与 Python 独立实现对拍（滞后 0 / 2 / 7，含同日多条与空日）")
    func matchesPythonReference() throws {
        let expected: [Int: [[Double]]] = [
            0: [
                [0.015404162998240352, 0.008488160311656973, -0.01248079730571667],
                [0.008488160311656978, 0.1382638419733167, -0.04740446771370524],
                [-0.012480797305716669, -0.04740446771370523, 0.03710840835911063],
            ],
            2: [
                [0.0027278523301137655, -0.011962884365758032, 0.0017768385009071838],
                [-0.011962884365758033, 0.18067903600881188, -0.031672109281620855],
                [0.001776838500907183, -0.031672109281620855, 0.01868671885443319],
            ],
            7: [
                [0.0028684206341179725, -0.01605123935219602, 0.0010793238152806315],
                [-0.016051239352196017, 0.21743832562581414, -0.01951817279302268],
                [0.0010793238152806313, -0.019518172793022676, 0.011719110583969853],
            ],
        ]
        for lag in [0, 2, 7] {
            let v = try #require(DayClusteredHAC.covariance(design: Self.hacDesign, residuals: Self.hacResiduals, dayIndex: Self.hacDays, lag: lag))
            let reference = try #require(expected[lag])
            let scale = reference.flatMap { $0 }.map(abs).max() ?? 1
            for i in 0..<3 {
                for j in 0..<3 {
                    #expect(isApproximatelyEqual(v[i][j], reference[i][j], tolerance: 1e-10 * scale), "lag \(lag) (\(i), \(j))")
                }
                // 逐位对称（只算上三角再镜像）。
                for j in 0..<3 {
                    #expect(v[i][j] == v[j][i])
                }
            }
        }
    }

    // MARK: - 结构性质

    @Test("HAC：每日一个单元且滞后 0 时退化为 HC0 夹心")
    func reducesToHC0() throws {
        // 两列设计的 HC0 = (X'X)⁻¹ (Σ x x' e²) (X'X)⁻¹，这里用 2 × 2 的显式逆公式在测试里独立算。
        let x: [[Double]] = [[1, 0.5], [1, -0.5], [1, 0.5], [1, 0.5], [1, -0.5], [1, -0.5], [1, 0.5]]
        let e = [0.4, -0.1, 0.25, -0.6, 0.3, 0.05, -0.2]
        let days = [0, 1, 2, 5, 6, 9, 10]      // 每日一条（间隔在滞后 0 下无关）
        let v = try #require(DayClusteredHAC.covariance(design: x, residuals: e, dayIndex: days, lag: 0))

        var a = [[0.0, 0.0], [0.0, 0.0]]
        var meat = [[0.0, 0.0], [0.0, 0.0]]
        for (row, r) in zip(x, e) {
            for i in 0..<2 {
                for j in 0..<2 {
                    a[i][j] += row[i] * row[j]
                    meat[i][j] += row[i] * row[j] * r * r
                }
            }
        }
        let det = a[0][0] * a[1][1] - a[0][1] * a[1][0]
        let inverse = [[a[1][1] / det, -a[0][1] / det], [-a[1][0] / det, a[0][0] / det]]
        for i in 0..<2 {
            for j in 0..<2 {
                var hc0 = 0.0
                for c in 0..<2 {
                    for d in 0..<2 {
                        hc0 += inverse[i][c] * meat[c][d] * inverse[d][j]
                    }
                }
                #expect(isApproximatelyEqual(v[i][j], hc0, tolerance: 1e-14), "(\(i), \(j))")
            }
        }
    }

    @Test("HAC：把每个单元复制成同日两条，SE 不变（小样本校正前）")
    func duplicatingWithinDayKeepsStandardErrors() throws {
        // 按日聚合的性质：同日两条完全相同的行不带来新信息。X'X 翻倍、S_d 翻倍 → (X'X)⁻¹ Ω (X'X)⁻¹ 不变。
        // 逐单元（不按日聚合）的 HAC 会把 SE 缩小约 √2——变异验证 1 就是把聚合换成逐单元，本测试转红。
        for lag in [0, 2, 7] {
            let once = try #require(DayClusteredHAC.covariance(
                design: Self.hacDesign, residuals: Self.hacResiduals, dayIndex: Self.hacDays, lag: lag
            ))
            let twice = try #require(DayClusteredHAC.covariance(
                design: Self.hacDesign.flatMap { [$0, $0] },
                residuals: Self.hacResiduals.flatMap { [$0, $0] },
                dayIndex: Self.hacDays.flatMap { [$0, $0] },
                lag: lag
            ))
            for j in 0..<3 {
                let se = once[j][j].squareRoot()
                #expect(isApproximatelyEqual(twice[j][j].squareRoot(), se, tolerance: 1e-12 * se), "lag \(lag) 列 \(j)")
            }
        }
    }

    @Test("HAC：日级 AR(1) 结局上滞后 7 的 SE 大于滞后 0")
    func autocorrelationWidensStandardError() throws {
        // 每日一个单元、结局是 φ = 0.7 的 AR(1)：截距（均值）的 SE 在滞后 7 下应明显更大（长期方差 / 短期方差 = (1+φ)/(1−φ) ≈ 5.7）。
        var rng = SimulationRNG(seed: 0xA11CE)
        var y: [Double] = []
        var level = 0.0
        for _ in 0..<200 {
            level = 0.7 * level + rng.gaussian()
            y.append(level)
        }
        let design = y.map { _ in [1.0] }
        let mean = y.reduce(0, +) / Double(y.count)
        let residuals = y.map { $0 - mean }
        let days = Array(0..<y.count)
        let lag0 = try #require(DayClusteredHAC.covariance(design: design, residuals: residuals, dayIndex: days, lag: 0))
        let lag7 = try #require(DayClusteredHAC.covariance(design: design, residuals: residuals, dayIndex: days, lag: 7))
        #expect(lag7[0][0].squareRoot() > 1.5 * lag0[0][0].squareRoot())
    }

    @Test("Bartlett 权重按日历日，空日计入间隔")
    func bartlettWeightsUseCalendarDays() throws {
        // 单列 x = 1、两条残差 a、b：V = Ω / (Σx²)² = Ω / 4，Ω = a² + b² + 2 w(Δ) a b，w(Δ) = 1 − Δ/(L+1)（Δ > L 时为 0）。
        let a = 0.3
        let b = -0.7
        func variance(days: [Int], lag: Int) throws -> Double {
            try #require(DayClusteredHAC.covariance(design: [[1], [1]], residuals: [a, b], dayIndex: days, lag: lag))[0][0]
        }
        func expected(gap: Int, lag: Int) -> Double {
            let w = gap > lag ? 0 : 1 - Double(gap) / Double(lag + 1)
            return (a * a + b * b + 2 * w * a * b) / 4
        }
        // 相邻日（间隔 1）与隔一个空日（间隔 2）的权重不同：按日历日而不是按「第几个有单元的日」。
        #expect(isApproximatelyEqual(try variance(days: [0, 1], lag: 2), expected(gap: 1, lag: 2), tolerance: 1e-15))
        #expect(isApproximatelyEqual(try variance(days: [0, 2], lag: 2), expected(gap: 2, lag: 2), tolerance: 1e-15))
        #expect(try variance(days: [0, 1], lag: 2) != (try variance(days: [0, 2], lag: 2)))
        // 间隔超过滞后：没有交叉项。
        #expect(isApproximatelyEqual(try variance(days: [0, 3], lag: 2), expected(gap: 3, lag: 2), tolerance: 1e-15))
        #expect(isApproximatelyEqual(try variance(days: [0, 8], lag: 7), (a * a + b * b) / 4, tolerance: 1e-15))
        // 滞后 7 的最后一个非零权重 1/8 在间隔 7。
        #expect(isApproximatelyEqual(try variance(days: [3, 10], lag: 7), (a * a + b * b + 2 * 0.125 * a * b) / 4, tolerance: 1e-15))
        // 同日（间隔 0）是一个日和：Ω = (a + b)²。
        #expect(isApproximatelyEqual(try variance(days: [4, 4], lag: 7), (a + b) * (a + b) / 4, tolerance: 1e-15))
        // 行的先后不影响：日序号不必升序传入。
        #expect(try variance(days: [2, 0], lag: 2) == (try variance(days: [0, 2], lag: 2)))
    }

    @Test("输入不一致或设计奇异时返回 nil，不出 NaN")
    func invalidInputsReturnNil() {
        let design: [[Double]] = [[1, 1], [1, 1], [1, 1]]          // 第二列与截距共线
        #expect(DayClusteredHAC.covariance(design: design, residuals: [0.1, 0.2, 0.3], dayIndex: [0, 1, 2], lag: 1) == nil)
        #expect(DayClusteredHAC.covariance(design: [], residuals: [], dayIndex: [], lag: 7) == nil)
        #expect(DayClusteredHAC.covariance(design: [[1], [1]], residuals: [0.1], dayIndex: [0, 1], lag: 0) == nil)
        #expect(DayClusteredHAC.covariance(design: [[1], [1]], residuals: [0.1, 0.2], dayIndex: [0], lag: 0) == nil)
        #expect(DayClusteredHAC.covariance(design: [[1, 0], [1]], residuals: [0.1, 0.2], dayIndex: [0, 1], lag: 0) == nil)
        #expect(DayClusteredHAC.covariance(design: [[1], [1]], residuals: [0.1, 0.2], dayIndex: [0, 1], lag: -1) == nil)
        #expect(DayClusteredHAC.covariance(design: [[1], [1]], residuals: [0.1, .nan], dayIndex: [0, 1], lag: 0) == nil)
        #expect(DayClusteredHAC.covariance(design: [[1], [.infinity]], residuals: [0.1, 0.2], dayIndex: [0, 1], lag: 0) == nil)
    }
}
