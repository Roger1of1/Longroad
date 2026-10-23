import Foundation
import SceneEngine

extension AppCoreConstants {

    // MARK: - 规格 10.3「校准」：精神预报的自评校准（阶段 4 Task 11）

    /// 标签、运行记录与个人参数的落点。校准本身的常量（≥ 30 条、四个网格、每 4 周、一格、26 周窗）在 `SceneConstants.Forecast.Calibration`，
    /// 这里只放 app 进程的键与事件种类（阶段 4 计划「SharedDefaults 新键」「新事件种类」）。记分卡的事件种类 `"forecastScorecard"` 与类型放在
    /// 一起（`ForecastScorecard.eventKind`，`lr-inspect` 不依赖 AppCore 也要读）。
    public enum ForecastCalibration {
        /// 个人参数与校准节拍（`ForecastCalibrationState`，`CanonicalJSON` 编码）在 App Group defaults 里的键。
        public static let defaultsKey = "forecast.calibration"
        /// A session or reading-stretch self-rating label (detail = `ForecastLabel`, `CanonicalJSON`): one per self-rated reading
        /// session the person ended and one per rated reading stretch. Outcome `.sessionRating` (SceneEngine 3.7.0, research handoff
        /// LP2): kept and identifiable, but it never calibrates or scores the energy forecast.
        public static let labelEventKind = ForecastLabel.sessionEventKind
        /// Labels from feel check-ins (phase 7 Task 22; detail is a `ForecastLabel`; reference time = check-in time), stored apart from
        /// session ratings (ruling R-P7-E9). Since SceneEngine 3.7.0 (LP2) each check-in writes an `.energy` label when energy was
        /// answered and a `.feeling` label; there is no energy-else-feel fallback. Only `.energy` labels calibrate and score the
        /// forecast. Per local day and slot only the latest check-in's labels are kept (`ForecastCalibrationJob.checkInLabels`).
        public static let checkInLabelEventKind = ForecastLabel.checkInEventKind
        /// 一次校准运行（detail = `ForecastCalibrationRun`，`CanonicalJSON` 编码）：真正跑了才有，没动参数也记。
        public static let runEventKind = ForecastCalibrationRun.eventKind
    }
}
