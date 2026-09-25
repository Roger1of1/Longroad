import Foundation
import ModelEngine
import VitalsCore

/// 长期层激活的一天里，ln rMSSD 专用趋势滤波器（`LongTermTrendFilter`）的斜率后验与长期层评估的其余输入（裁定 R-F3）。
///
/// 趋势滤波器每天照常推进、与评估与否无关；评估只是在某些天读它。所以同一条轨迹上，可信水平、节拍与幅度门的任意组合都能离线重评
///（`HRVTrendReevaluation`），只有趋势折扣要让引擎重跑。读法与引擎第 8 步逐项相同：`advance` 之后快照里的专用滤波器状态
///（第 6a 步已推进、第 8 步之后不再动）、按快照的改标与当天输出的有效标签数的 56 天样本数、「校准中」、距上次整体评估的天数。
public struct HRVTrendSample: Sendable, Equatable {
    /// β̂（ln / 夜）。
    public let slope: Double
    /// Var(β̂)（观测尺度，R-3-8）。
    public let slopeVariance: Double
    /// 逆伽马的自由度 n_t（Student-t 分位用）。
    public let degreesOfFreedom: Double
    /// 56 天窗内的有效观测数（`EngineRunner.longTermSampleCount`）。
    public let sampleCount56Days: Int
    /// 专用滤波器重新初始化后的「校准中」（第 8 步跳过它）。
    public let isRecalibrating: Bool
    /// t − 长期层最近一次整体评估的日子（整体评估当天为 0）。
    public let daysSinceLayerEvaluation: Int

    public init(
        slope: Double, slopeVariance: Double, degreesOfFreedom: Double, sampleCount56Days: Int, isRecalibrating: Bool,
        daysSinceLayerEvaluation: Int
    ) {
        self.slope = slope
        self.slopeVariance = slopeVariance
        self.degreesOfFreedom = degreesOfFreedom
        self.sampleCount56Days = sampleCount56Days
        self.isRecalibrating = isRecalibrating
        self.daysSinceLayerEvaluation = daysSinceLayerEvaluation
    }

    /// `advance(… at: t)` 之后读。`stateDimension` = 该档案下专用滤波器布局的维度（`FeatureModelSpecs.longTermTrendSpec`）；
    /// 状态维度对不上（损坏，第 8 步同样不评）或长期层还没整体评估过时为 nil。
    public init?(
        snapshot: EngineSnapshot, rows: [FeatureRow], at t: Int, todayLabels: Set<ContextLabel>, stateDimension: Int
    ) {
        guard let trend = snapshot.longTermTrends[.lnRMSSD], let lastLayerEvaluation = snapshot.lastLongTermEvalDay else {
            return nil
        }
        let dlm = trend.filter.dlm
        guard stateDimension >= 2,
              dlm.mean.count == stateDimension,
              dlm.covariance.count == stateDimension * stateDimension
        else { return nil }
        self.init(
            slope: dlm.mean[1],
            slopeVariance: dlm.covariance[1 * stateDimension + 1],
            degreesOfFreedom: dlm.degreesOfFreedom,
            sampleCount56Days: EngineRunner.longTermSampleCount(
                key: .lnRMSSD, rows: rows, at: t, todayLabels: todayLabels, relabels: snapshot.relabels
            ),
            isRecalibrating: trend.stateGuard.isRecalibrating(at: t),
            daysSinceLayerEvaluation: t - lastLayerEvaluation
        )
    }
}

/// 在逐日记下的 `HRVTrendSample` 上按某个 `LongTermTrendSettings` 重评 ln rMSSD 的长期发现（裁定 R-F3 的网格）。
/// 趋势折扣必须是跑这条轨迹时的折扣（斜率后验由它决定）；可信水平、节拍与幅度门任取。判定走 `LongTermChangeTest` 同一段代码，
/// 节拍走 `LongTermTrendSettings.isEvaluationDay`——与引擎第 8 步是同一个函数，所以设置等于跑引擎时的设置时结果逐位相同
///（`HRVTuningTally.engineMismatches` 在全部人群上核对）。
public enum HRVTrendReevaluation {

    /// 该设置下这一天的 ln rMSSD 长期发现。
    public static func finding(on day: DayTrace, settings: LongTermTrendSettings) -> LongTermFinding? {
        guard let sample = day.hrvTrend,
              !sample.isRecalibrating,
              settings.isEvaluationDay(daysSinceLayerEvaluation: sample.daysSinceLayerEvaluation)
        else { return nil }
        return LongTermChangeTest.evaluate(
            key: .lnRMSSD,
            slope: sample.slope,
            slopeVariance: sample.slopeVariance,
            degreesOfFreedom: sample.degreesOfFreedom,
            sampleCount56Days: sample.sampleCount56Days,
            dayIndex: day.row,
            credibleLevel: settings.credibleLevel,
            magnitudeGate: settings.magnitudeGate
        )
    }

    /// 该设置下整条轨迹的 ln rMSSD 长期发现（按天序）。
    public static func events(in days: [DayTrace], settings: LongTermTrendSettings) -> [DetectionEvent] {
        days.compactMap { day in
            finding(on: day, settings: settings).map {
                DetectionEvent(row: day.row, night: day.night, key: .lnRMSSD, isImprovement: $0.isImprovement)
            }
        }
    }
}
