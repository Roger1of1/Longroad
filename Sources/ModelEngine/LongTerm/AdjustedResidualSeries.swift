import Foundation
import VitalsCore

/// 长期层推断用的调整后序列（阶段 7 Task 17，计划 T17「规则」）：r_s = y_s − β̂′x_s − 指示项_s − 周期项_s。
///
/// - β̂、指示系数与周期状态取**评估日**的滤波器后验（`state`），应用到窗内全部天；趋势块（水平与斜率）不扣——r 留下的就是水平 + 噪声，
///   对日下标回归的斜率即长期变化。旋转 Fourier（`StateBlock.fourier`）的周期项按 G 倒转回第 s 天：谐波 j 的贡献
///   cos(kω_j)·a_j + sin(kω_j)·b_j，k = s − t；锚定 Fourier 按第 s 天的相位（`Regressors.phase`，nil 为 0）。
/// - 只收入滤波的夜，标签剔除同滤波器：观测非 nil（`FeatureFilter.observationValue`，按有效标签——之前的行并上此刻的事后改标，
///   评估日取 `todayRow`，与长期层样本数同一口径）、掩码不是 `.none`（TRAVEL / ALTITUDE）、有回归块时协变量统计量已建立；
///   缺的协变量列按列均值（与滤波器的边缘化同一个 F̄）。确认层冻结只把掩码降为 `.regressionOnly`，观测照样进滤波，这里照收。
/// - 纯函数、确定性；按日升序返回。
public enum AdjustedResidualSeries {

    /// 序列的一项：日下标（行下标，占位行保证 = 日历天）与调整后的值。
    public struct Point: Sendable, Equatable {
        public let day: Int
        public let value: Double

        public init(day: Int, value: Double) {
            self.day = day
            self.value = value
        }
    }

    /// `days` 与 `rows.indices`、`...t` 取交集。`regressorsAt(s)` 给第 s 行的协变量（与第 2 步同一个构建器、同一条相位规则）。
    /// 状态布局与 `spec` 不符时返回空。
    static func points(
        key: FeatureKey, rows: [FeatureRow], days: ClosedRange<Int>, evaluationDay t: Int, todayRow: FeatureRow,
        relabels: [Int: ContextLabel], state: DLMState, spec: DLMSpec, regressorsAt: (Int) -> Regressors
    ) -> [Point] {
        let dimension = spec.stateDimension
        guard state.mean.count == dimension else { return [] }
        let hasRegression = spec.blocks.contains { $0.isRegression }
        let lower = max(days.lowerBound, 0)
        let upper = min(days.upperBound, t, rows.count - 1)
        guard lower <= upper else { return [] }
        var result: [Point] = []
        for s in lower...upper {
            let row: FeatureRow
            if s == t {
                row = todayRow
            } else if let relabel = relabels[s] {
                row = rows[s].adding(labels: [relabel])
            } else {
                row = rows[s]
            }
            guard let value = FeatureFilter.observationValue(key: key, row: row),
                  FeatureFilter.mask(key: key, labels: row.labels, cusumFrozen: false) != .none else { continue }
            let regressors = regressorsAt(s)
            let regressorValues: [Double]
            if hasRegression {
                guard regressors.isEstablished, regressors.values.count == regressors.columnMeans.count else { continue }
                regressorValues = zip(regressors.values, regressors.columnMeans).map { value, mean in value ?? mean }
            } else {
                regressorValues = []
            }
            guard let adjustment = adjustment(
                spec: spec, mean: state.mean, regressors: regressorValues, indicator: regressors.indicator,
                phase: regressors.phase, daysFromEvaluation: s - t
            ) else { continue }
            let adjusted = value - adjustment
            guard adjusted.isFinite else { continue }
            result.append(Point(day: s, value: adjusted))
        }
        return result
    }

    /// 非趋势块在第 s 天（距评估日 `daysFromEvaluation` 天，≤ 0）的贡献之和。回归量个数与回归块不符时 nil。
    static func adjustment(
        spec: DLMSpec, mean: [Double], regressors: [Double], indicator: Double, phase: Double?, daysFromEvaluation k: Int
    ) -> Double? {
        var total = 0.0
        var offset = 0
        var regressorOffset = 0
        for block in spec.blocks {
            switch block {
            case .level, .trend:
                break
            case .regression(let count, _):
                guard regressorOffset + count <= regressors.count else { return nil }
                for j in 0..<count {
                    total += regressors[regressorOffset + j] * mean[offset + j]
                }
                regressorOffset += count
            case .indicator:
                total += indicator * mean[offset]
            case .fourier(let harmonics, let period, _):
                for j in 1...harmonics {
                    let angle = Double(k) * 2 * Double.pi * Double(j) / period
                    let a = mean[offset + 2 * (j - 1)]
                    let b = mean[offset + 2 * (j - 1) + 1]
                    total += cos(angle) * a + sin(angle) * b
                }
            case .anchoredFourier(let harmonics, _):
                if let phase {
                    for j in 1...harmonics {
                        let angle = Double(j) * phase
                        total += cos(angle) * mean[offset + 2 * (j - 1)] + sin(angle) * mean[offset + 2 * (j - 1) + 1]
                    }
                }
            }
            offset += block.dimension
        }
        guard regressorOffset == regressors.count else { return nil }
        return total
    }
}
