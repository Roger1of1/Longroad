import AppCore
import Foundation
import SceneEngine

/// 方法页上本人的两样结果：个人实验的三态显示（规格 9.3，只进方法页；裁定 R-P6-13）与精神预报的记分卡（规格 7.x「只在详情层」，
/// 阶段 7 Task 26、裁定 R-P7-F6；用户需求「显示过去预报的命中率」，阶段 6 收口接上）。
@MainActor
public protocol ExperimentStatusPort: AnyObject {
    /// 个人实验的显示（规格 9.3）：最新一份周分析与生命周期状态（`ExperimentStatusReader`）；读不出来为 `.unavailable`。
    func experimentStatus() async -> ExperimentDisplay
    /// 库里最新一份记分卡；可评分的标签不够（< 20 条）或还没评过时 nil——方法页照 `ForecastScorecardCopy` 说「攒够 N 条后打分」。
    func forecastScorecard() async -> ForecastScorecard?
}
