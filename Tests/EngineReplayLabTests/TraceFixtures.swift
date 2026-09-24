import Foundation
import ModelEngine
import VitalsCore
@testable import EngineReplayLab

/// 手搭的逐日轨迹：计数逻辑的单元测试不跑引擎。
enum TraceFixtures {

    static let allLayers = ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: true, behavior: true, swcBand: true)

    static func day(
        _ row: Int,
        night: Int? = nil,
        layers: ActiveLayers = allLayers,
        labels: Set<ContextLabel> = [],
        acute: AcuteVerdict = .none,
        isYellow: Bool = false,
        statistic: Double = 0,
        isRed: Bool = false,
        residual: Double? = 0,
        threshold: Double = 4,
        hasContextLabel: Bool = false,
        resetBeforeStep: Bool = false,
        kiviniemi: Bool = false,
        band: BandPosition = .within,
        longTerm: [LongTermFinding] = [],
        behavior: [BehaviorFinding] = [],
        calibration: ARCalibrationResult? = nil,
        respiratoryZ: Double? = nil,
        skinTempZ: Double? = nil,
        activePhi: Double? = 0.4
    ) -> DayTrace {
        DayTrace(
            row: row, night: night ?? row, isScored: true, daytimeSpan: 1, layers: layers, labels: labels,
            acute: acute, isYellow: isYellow, cusumStatistic: statistic, cusumIsRed: isRed, cusumResidual: residual,
            rhr: nil, rhrMedian: nil, rhrMAD: nil, respiratoryZ: respiratoryZ, skinTempZ: skinTempZ,
            threshold: threshold, hasContextLabel: hasContextLabel,
            resetBeforeStep: resetBeforeStep, kiviniemiTrigger: kiviniemi, band: band,
            longTermFindings: longTerm, behaviorFindings: behavior, calibration: calibration, activePhi: activePhi
        )
    }

    static func longTermFinding(_ key: FeatureKey, improvement: Bool, at day: Int, change: Double = -3) -> LongTermFinding {
        LongTermFinding(
            key: key, cumulativeChange: change, credibleInterval: (change - 1)...(change + 1),
            isImprovement: improvement, exceedsMDC: true, exceedsMCID: true, evaluatedAtDay: day
        )
    }

    static func behaviorFinding(_ key: FeatureKey) -> BehaviorFinding {
        BehaviorFinding(key: key, slopePerWeek: -500, probabilityDeclining: 0.97, cumulativeChange: -3_500, weeks: 8)
    }

    /// 一个小用户（生活计划只用来给夜 → 日历周的映射）。
    static func user(days: Int = 120) -> SyntheticUser {
        SyntheticUser.generate(populationSeed: 7, userIndex: 0, dayRange: days...days)
    }

    static func trace(_ days: [DayTrace], relabels: [Int: ContextLabel] = [:]) -> UserRunTrace {
        UserRunTrace(scenario: .null, effects: [], rows: [], days: days, finalRelabels: relabels)
    }
}
