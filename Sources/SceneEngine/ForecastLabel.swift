import Foundation

/// 精神预报的一条校准标签（规格 10.3「校准」；阶段 4 计划 Task 11；阶段 7 Task 26 并入感觉打卡）。
///
/// 两个来源，同一结构：会话自评落定时落成 `forecastLabel` 事件（参考时刻 = 本人结束的读书会话的结束时刻，分段自评 = 该读段结束）；
/// 感觉打卡落成 `forecastCheckInLabel` 事件（精力，没有精力用感觉；参考时刻 = 打卡时刻）。评分 1–5，带当时场景用的预报输入。
/// 校准与记分卡只从 `inputs` 按候选参数重算参考时刻的天气档，不存天气本身——参数一变天气就变。
public struct ForecastLabel: Sendable, Equatable, Codable {
    /// 会话自评标签的事件种类（`AppCoreConstants.ForecastCalibration.labelEventKind` 取它；`lr-inspect` 不依赖 AppCore 也要数）。
    public static let sessionEventKind = "forecastLabel"
    /// 感觉打卡标签的事件种类（`AppCoreConstants.ForecastCalibration.checkInLabelEventKind` 取它）。
    public static let checkInEventKind = "forecastCheckInLabel"

    /// 自评描述的时刻：取这一刻生效的天气档。
    public let referenceTime: Date
    /// 自评（1–5，越高越精神）。
    public let rating: Int
    /// 当时场景用的预报输入（起床时刻、睡眠段、习惯起床、最近运动结束、时区）。
    public let inputs: ForecastInputs

    public init(referenceTime: Date, rating: Int, inputs: ForecastInputs) {
        self.referenceTime = referenceTime
        self.rating = rating
        self.inputs = inputs
    }
}
