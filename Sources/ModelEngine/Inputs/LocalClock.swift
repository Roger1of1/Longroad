import Foundation

/// 日内钟点的环形折返。`CovariateBuilder`（就寝偏移）与 `BehaviorTrendTest`（睡眠中点）共用这一份，
/// 不再各写一个私有副本；日内秒数本身由 VitalsCore 的 `Calendar.localSecondsOfDay(_:offset:)` 给出。
enum LocalClock {

    /// 把两个日内秒数的差折到 [−43 200, +43 200]：大于半天减一天，小于负半天加一天。
    /// 输入必然在 (−86 400, 86 400) 内，折一次就够。与阶段 1 `ContextLabeler.isLate` 同一规则。
    static func foldToHalfDay(_ delta: TimeInterval) -> TimeInterval {
        var folded = delta
        if folded > EngineParameters.Covariates.halfDaySeconds {
            folded -= EngineParameters.Covariates.secondsPerDay
        }
        if folded < -EngineParameters.Covariates.halfDaySeconds {
            folded += EngineParameters.Covariates.secondsPerDay
        }
        return folded
    }
}
