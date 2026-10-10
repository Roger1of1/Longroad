import AppCore
import AppPresentation
import Foundation
import SceneEngine
import os

/// 阶段 6 第 7.1 节：组合根遵守 `ExperimentStatusPort`（Task 12）。每次现读：库里最新一条周分析 + App Group 的生命周期 + 当前的实验开关
///（`ExperimentStatusReader`，纯读、不写；读不出来如实返回 `unavailable`）。
extension AppEnvironment: ExperimentStatusPort {

    func experimentStatus() async -> ExperimentDisplay {
        await ExperimentStatusReader(store: store, defaults: defaults).read(enabled: preferences.experimentEnabled)
    }

    /// 库里最新一份记分卡（`ForecastCalibrationJob` 每 4 周校准时写）；读不出来按「还没有」。DEBUG 的 UI 测试首页场景由样例来源答
    ///（`uiTestReadouts`，D-UI-10 第 22 条）。
    func forecastScorecard() async -> ForecastScorecard? {
        #if DEBUG
        if let canned = Self.uiTestReadouts {
            return canned.scorecard
        }
        #endif
        do {
            return try await ForecastCalibrationJob.latestScorecard(store: store)
        } catch {
            logger.error("读记分卡失败：\(String(describing: error), privacy: .public)")
            return nil
        }
    }
}
