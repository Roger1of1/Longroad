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
        /// 一条校准标签（detail = `ForecastLabel`，`CanonicalJSON` 编码）：本人结束的读书会话自评、分段自评各一条。
        public static let labelEventKind = ForecastLabel.sessionEventKind
        /// 感觉打卡的精力作的标签（阶段 7 Task 22，detail 同为 `ForecastLabel`：精力，没有精力用感觉；参考时刻 = 打卡时刻）。与会话自评分开
        /// 落（裁定 R-P7-E9）；阶段 7 Task 26 起校准与记分卡两种一起读，同一当地日同一时段只留最后一条（`ForecastCalibrationJob.checkInLabels`）。
        /// Since SceneEngine 3.7.0 (LP2) each payload declares its `outcome`: session-kind events hold `.sessionRating` labels;
        /// check-in events hold an `.energy` label (when energy was answered) and a `.feeling` label. Only `.energy` calibrates.
        public static let checkInLabelEventKind = ForecastLabel.checkInEventKind
        /// 一次校准运行（detail = `ForecastCalibrationRun`，`CanonicalJSON` 编码）：真正跑了才有，没动参数也记。
        public static let runEventKind = ForecastCalibrationRun.eventKind
    }
}
