import Foundation

extension AppCoreConstants {

    // MARK: - 规格 10.3「校准」：精神预报的自评校准（阶段 4 Task 11）

    /// 标签、运行记录与个人参数的落点。校准本身的常量（≥ 40 条、网格、每 4 周、一格、26 周窗）在 `SceneConstants.Forecast.Calibration`，
    /// 这里只放 app 进程的键与事件种类（阶段 4 计划「SharedDefaults 新键」「新事件种类」）。
    public enum ForecastCalibration {
        /// 个人参数与校准节拍（`ForecastCalibrationState`，`CanonicalJSON` 编码）在 App Group defaults 里的键。
        public static let defaultsKey = "forecast.calibration"
        /// 一条校准标签（detail = `ForecastLabel`，`CanonicalJSON` 编码）：本人结束的读书会话自评、分段自评各一条。
        public static let labelEventKind = "forecastLabel"
        /// 一次校准运行（detail = `ForecastCalibrationRun`，`CanonicalJSON` 编码）：真正跑了才有，没动参数也记。
        public static let runEventKind = "forecastCalibration"
    }
}
