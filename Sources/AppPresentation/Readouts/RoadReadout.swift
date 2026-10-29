import Foundation
import SceneEngine

/// 今天的路（首页第四条与今天的路详情页；调研地图 map-ports-coverage 第 4.4 节，D-UI-10 第 8 条）。纯函数，只做选择与取整，不另算。
///
/// - **走了多少**：画面此刻的位置 u（`SceneScreenModel.parameters(at:under:)` 的 `position`，已含会话走动段的 Δu），四舍五入成百分数
///   （「62% of today’s road」）；微缩图的实线画到 u，余下是虚线（样稿 `markRoad`：不是投影 û）。
/// - **步数**：今天到此刻的步数（`SceneTodayDetail.stepsNow`，四舍五入）；没有任何步数样本为 nil（值写「—」）。
/// - **上下文**：首跑（还没有已结算的快照，T36 的位置只按今天的步数在参照阶梯上走）→「steps only so far」；昨晚睡着的时长在
///  （报告的 TST，路的睡眠项就是它）→「slept 7 h 20 min」；不在 →「sleep not in yet」。
/// - **还没有**：没有画（锁定、还没有快照，调用方传 nil），或既没有步数样本、小人也停在起点（手表没戴够、健康数据读不到：u 固定为 0，
///   那不是数据）。
public struct RoadReadout: Sendable, Equatable {

    public enum Context: Sendable, Equatable {
        /// 昨晚睡着的时长（小时，TST）。
        case slept(hours: Double)
        /// 首跑：只有今天的步数。
        case stepsOnly
        /// 昨晚的睡眠还没进来。
        case sleepNotIn
    }

    public enum State: Sendable, Equatable {
        case reading(RoadReadout)
        case waiting
    }

    /// u × 100 四舍五入（0…100）。
    public let percent: Int
    /// u（0…1，钳过）。
    public let position: Double
    /// 今天到此刻的步数；没有步数样本为 nil。
    public let steps: Int?
    public let context: Context

    public init(percent: Int, position: Double, steps: Int?, context: Context) {
        self.percent = percent
        self.position = position
        self.steps = steps
        self.context = context
    }

    /// `parameters` = 画面此刻的语义参数（没有画时传 nil）；`stepsNow` = 今天到此刻的步数；`sleptHours` = 昨晚睡着的时长；
    /// `firstRun` = 还没有已结算的快照。
    public static func make(parameters: SceneParameters?, stepsNow: Double?, sleptHours: Double?, firstRun: Bool) -> State {
        guard let parameters, parameters.position.isFinite else { return .waiting }
        let steps = stepsNow.flatMap { $0.isFinite && $0 >= 0 ? Int($0.rounded()) : nil }
        let position = min(max(parameters.position, 0), 1)
        if steps == nil, position <= 0 { return .waiting }
        let context: Context
        if firstRun {
            context = .stepsOnly
        } else if let sleptHours, sleptHours.isFinite, sleptHours > 0 {
            context = .slept(hours: sleptHours)
        } else {
            context = .sleepNotIn
        }
        return .reading(RoadReadout(percent: Int((position * 100).rounded()), position: position, steps: steps, context: context))
    }
}
