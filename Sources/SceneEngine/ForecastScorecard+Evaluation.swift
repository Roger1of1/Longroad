import Foundation

extension ForecastScorecard {

    private static let secondsPerWeek: TimeInterval = 7 * 86_400

    /// 截止 `now` 的记分卡（类型注释）。纯函数、确定性：同样的标签、运行记录与截止逐位相同，与两者的输入顺序无关。
    ///
    /// 1. 有效标签 = 参考时刻在 [now − 26 周, now)、在起床之后（天气档有定义）、评分在 1…5；按 (参考时刻, 评分) 升序。
    ///    Only `.energy` labels are scored (3.7.0, LP2: `ForecastCalibrator.trainsEnergyForecast`); the persistence baseline repeats
    ///    the previous energy answer.
    /// 2. 第 i 条（i ≥ 1）评分：预报 = 当时生效参数下的天气档（`parameters(at:runs:)`）的档；恒报多云 = 中档；照抄 = 第 i − 1 条的档。
    /// 3. n = 有效条数 − 1 < 20 → nil。
    public static func evaluate(labels: [ForecastLabel], runs: [ForecastCalibrationRun], now: Date) -> ForecastScorecard? {
        let windowStart = now.addingTimeInterval(-Double(SceneConstants.Forecast.Scorecard.windowWeeks) * secondsPerWeek)
        let history = sortedRuns(runs)
        var usable: [(label: ForecastLabel, band: ForecastRatingBand)] = []
        for label in labels where ForecastCalibrator.trainsEnergyForecast(label) && label.referenceTime >= windowStart && label.referenceTime < now {
            guard label.referenceTime >= label.inputs.wakeTime, let band = ForecastRatingBand(rating: label.rating) else { continue }
            usable.append((label, band))
        }
        usable.sort { lhs, rhs in
            if lhs.label.referenceTime != rhs.label.referenceTime { return lhs.label.referenceTime < rhs.label.referenceTime }
            return lhs.label.rating < rhs.label.rating
        }
        let total = usable.count - 1
        guard total >= SceneConstants.Forecast.Scorecard.minimumLabels else { return nil }

        var forecastHits = 0
        var cloudyHits = 0
        var persistenceHits = 0
        var forecastOnlyVsCloudy = 0
        var cloudyOnly = 0
        var forecastOnlyVsPersistence = 0
        var persistenceOnly = 0
        for index in 1..<usable.count {
            let (label, band) = usable[index]
            let parameters = parameters(at: label.referenceTime, history: history)
            let forecastHit = forecastBand(label, parameters: parameters) == band
            let cloudyHit = band == .mid
            let persistenceHit = usable[index - 1].band == band
            if forecastHit { forecastHits += 1 }
            if cloudyHit { cloudyHits += 1 }
            if persistenceHit { persistenceHits += 1 }
            if forecastHit && !cloudyHit { forecastOnlyVsCloudy += 1 }
            if cloudyHit && !forecastHit { cloudyOnly += 1 }
            if forecastHit && !persistenceHit { forecastOnlyVsPersistence += 1 }
            if persistenceHit && !forecastHit { persistenceOnly += 1 }
        }
        return ForecastScorecard(
            evaluatedAt: now, sceneVersion: SceneEngine.version, labels: total,
            forecast: ForecastHitRate(hits: forecastHits, total: total),
            alwaysCloudy: ForecastHitRate(hits: cloudyHits, total: total),
            persistence: ForecastHitRate(hits: persistenceHits, total: total),
            versusAlwaysCloudy: .compare(forecastOnly: forecastOnlyVsCloudy, baselineOnly: cloudyOnly),
            versusPersistence: .compare(forecastOnly: forecastOnlyVsPersistence, baselineOnly: persistenceOnly),
            parameters: parameters(at: now, history: history)
        )
    }

    /// 参考时刻生效的天气档对应的三分档（`ForecastCalibrator.weatherOrdinal` 同一口径：从起床跑时刻表、滞回照算）；参考时刻早于起床 → nil。
    public static func forecastBand(_ label: ForecastLabel, parameters: ForecastParameters) -> ForecastRatingBand? {
        guard let ordinal = ForecastCalibrator.weatherOrdinal(label: label, parameters: parameters),
              let weather = Weather.allCases.first(where: { $0.rank == ordinal }) else { return nil }
        return ForecastRatingBand(weather: weather)
    }

    /// t 时刻生效的个人参数：`ranAt ≤ t` 的最后一次运行的 `to`；没有 → 规格初值（第一次运行之前没有个人参数）。
    public static func parameters(at t: Date, runs: [ForecastCalibrationRun]) -> ForecastParameters {
        parameters(at: t, history: sortedRuns(runs))
    }

    /// 按运行时刻升序（同一时刻的重复记录是同一轮补跑、逐位相同，稳定次序无关紧要）。
    private static func sortedRuns(_ runs: [ForecastCalibrationRun]) -> [ForecastCalibrationRun] {
        runs.enumerated()
            .sorted { lhs, rhs in lhs.element.ranAt != rhs.element.ranAt ? lhs.element.ranAt < rhs.element.ranAt : lhs.offset < rhs.offset }
            .map(\.element)
    }

    private static func parameters(at t: Date, history: [ForecastCalibrationRun]) -> ForecastParameters {
        history.last { $0.ranAt <= t }?.to ?? .initial
    }
}
