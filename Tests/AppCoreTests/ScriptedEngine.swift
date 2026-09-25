import Foundation
import Ingestion
import ModelEngine
import VitalsCore

/// 按脚本给当夜输出的引擎（阶段 7 Task 19 风险名单审查的端到端测试用）：`band` 为 nil = 引擎没有当夜输出（报告核心没建成的那条路）；
/// 否则带层按 `swcBand` 激活、带位置 `band`。不碰存储、不写 `engineRun` 事件。
actor ScriptedEngine: EngineRunning {
    private var band: BandPosition?
    private var swcBand = true

    func set(band: BandPosition?, swcBand: Bool = true) {
        self.band = band
        self.swcBand = swcBand
    }

    func run(upTo cycleID: CycleID, forceReplay: Bool) async throws -> DailyEngineOutput? {
        guard let band else { return nil }
        return DailyEngineOutput(
            cycleID: cycleID, dayIndex: 30,
            activeLayers: ActiveLayers(acuteRules: false, acuteCUSUM: false, longTerm: false, behavior: false, swcBand: swcBand),
            labels: [], features: [:], baselineZ: [:],
            acute: .none, acuteIsYellow: false, cusumStatistic: 0, cusumIsRed: false,
            band: band, swcRolling7Mean: 4.1, longTermFindings: [], behaviorFindings: [], degradations: []
        )
    }
}
