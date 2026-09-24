import Foundation

/// 精神预报的一条校准标签（规格 10.3「校准」：唯一的标签是 10.5 的会话自评；阶段 4 计划 Task 11）。
///
/// 由 app 在自评落定时落成 `forecastLabel` 事件：参考时刻 = 本人结束的读书会话的结束时刻（以后的分段自评 = 该读段结束），
/// 自评 1–5，与当时场景用的预报输入。校准只从 `inputs` 按候选参数重算参考时刻的天气档，不存天气本身——参数一变天气就变。
public struct ForecastLabel: Sendable, Equatable, Codable {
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
