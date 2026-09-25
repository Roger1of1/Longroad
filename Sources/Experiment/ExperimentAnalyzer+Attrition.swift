import Foundation

extension ExperimentAnalyzer {

    /// 每个因子的有效性门（阶段 7 Task 8，裁定 R-P7-10；口径见 `AttritionDiagnostics`）。每个因子都有键（没有可数的单元时两臂都是 0/0，不挡）。
    /// 纯函数：只数单元，与传入顺序无关。
    static func attritionDiagnostics(_ prepared: [PreparedUnit]) -> [ExperimentFactor: AttritionDiagnostics] {
        var result: [ExperimentFactor: AttritionDiagnostics] = [:]
        for factor in ExperimentFactor.allCases {
            var completion = (high: (x: 0, n: 0), low: (x: 0, n: 0))
            var response = (high: (x: 0, n: 0), low: (x: 0, n: 0))
            for fact in prepared {
                let unit = fact.unit
                guard let high = level(unit, factor), treatmentValue(fact, factor) != 0,
                      unit.promptDecision != nil, fact.eligibleExceptDuration,
                      let minutes = unit.effectiveMinutes, minutes > 0 else { continue }
                let completed = unit.readingCompleted == true
                let answered = unit.answeredPrompt
                if high {
                    completion.high.n += 1
                    if completed { completion.high.x += 1 }
                    if unit.wasPrompted {
                        response.high.n += 1
                        if answered { response.high.x += 1 }
                    }
                } else {
                    completion.low.n += 1
                    if completed { completion.low.x += 1 }
                    if unit.wasPrompted {
                        response.low.n += 1
                        if answered { response.low.x += 1 }
                    }
                }
            }
            result[factor] = AttritionDiagnostics(
                factor: factor,
                completionByArm: ArmProportions(
                    high: Proportion(successes: completion.high.x, trials: completion.high.n),
                    low: Proportion(successes: completion.low.x, trials: completion.low.n)
                ),
                responseByArm: ArmProportions(
                    high: Proportion(successes: response.high.x, trials: response.high.n),
                    low: Proportion(successes: response.low.x, trials: response.low.n)
                )
            )
        }
        return result
    }

    /// 单元在该因子上的臂（高 = 「多动」）；不在实验里或水平缺失为 nil。
    private static func level(_ unit: ExperimentUnit, _ factor: ExperimentFactor) -> Bool? {
        switch factor {
        case .walkLength: unit.walkBeforeHigh
        case .readingInterval: unit.intervalHigh
        }
    }

    /// 该因子的中心化处理值（与回归同一口径：p ∈ (0, 1) 且水平已知时非 0；走动因子 k = 0 恒 0）。
    private static func treatmentValue(_ fact: PreparedUnit, _ factor: ExperimentFactor) -> Double {
        switch factor {
        case .walkLength: fact.walk
        case .readingInterval: fact.interval
        }
    }
}
