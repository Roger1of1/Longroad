import Foundation

/// 身体年龄的呈现类别（阶段 7 计划第 4.2 节 `Insights.BodyAgeSummary.presentation`，裁定 R-P7-33：|显示 Δ| ≤ 4 为「与同龄人持平」，
/// ≥ 5 才说年轻 / 偏老——Oura ±5；Bonner 2022：年龄框架的负面情绪）。T3 立类型（裁定 R-P7-54），T7 加分类规则（`AgeParameters.Presentation`）。
/// No screen says it since 25 December 2026 (D-UI-25): the words beside the number go by the year, "3 years younger than your real age"
/// (`AppPresentation.BodyAgeFigures.comparison`). It stays as it is in reports and backups.
/// 它只是呈现口径，不进年龄换算。rawValue 是契约。画面的拐杖（`SceneEngine.BodyShapeSmoother`）与「偏老」同阈：平滑 Δ ≥ 5 出现、< 4.5 收起。
public enum BodyAgePresentation: String, Sendable, Codable, CaseIterable {
    case onParWithPeers
    case youngerThanPeers
    case olderThanPeers

    /// 显示整数 Δ（`BaselineAgeEstimate.displayedDelta`）→ 类别：|Δ| ≤ 4 持平、≤ −5 更年轻、≥ +5 偏老。
    public static func classify(displayDelta: Int) -> BodyAgePresentation {
        let band = AgeParameters.Presentation.onParMaximumYears
        if displayDelta > band { return .olderThanPeers }
        if displayDelta < -band { return .youngerThanPeers }
        return .onParWithPeers
    }
}
