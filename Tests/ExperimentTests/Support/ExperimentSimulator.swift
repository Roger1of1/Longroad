import Foundation
import FocusSession
import VitalsCore
@testable import Experiment

/// 测试支撑：按给定效应与日内相关生成单元（阶段 4 计划 Task 9）。
///
/// 每个日历日以 `sessionProbability` 开一场读书会话（空日照样占日序号，检验 HAC 的间隔）；会话由生产的 `ExperimentPlanner`
/// 规划（`ArmRandomizer` 抽臂，p = 0.5），读完前 R 段（R 在 `readingsPerSession` 里均匀取）后结束——前 R 个单元有效时长为
/// 预排段长、有结局，其后的单元有效时长 0（过短、不合格）。结局的潜变量：
///
///     y = baseline + β_w·W + β_i·I + β_wi·W·I + β_tier·tierCode + shift·[k = 0] + u_d + σ_ε·z
///
/// W、I 取**实际执行**的分钟数（走动 10、读段 25 记 1），u_d 是日效应 AR(1)（系数 `dayAR`、边际 SD `daySD`，按日历日推进，
/// 空日也推进），日内相关 = daySD² / (daySD² + σ_ε²)。自评 = round(y) 截到 1–5；心率 = y 原值、覆盖 1。
/// 全部随机性来自 `SimulationRNG(seed:)` 与 `ArmRandomizer`（种子 = `seed`），同一配置逐位同一输出。
///
/// 阶段 7 Task 8（主分析集）：读过的读段在走动段开始时仍在进行（`readingCompleted`）；有提示决定且抽中的单元在走动段开始后 1 分钟
/// 以 `.segmentPrompt` 应答（进主分析集），后面没有走动段的末段（兜底截断）只有会话结束的自评（只进敏感性分析）。
/// `outcomeUnits` 数的是进主分析集的单元（心率结局数全部有结局的单元）。
///
/// 阶段 7 Task 9（停止与应答模型，零假设模拟用；缺省全关，缺省路径的随机数序列与之前逐位相同）：
/// - **状态**：读段 k 的潜在状态 s = u_d + σ_ε·z（与结局同一个 z）；s < 0 为「状态差」。
/// - **停止**：`stopHazardPerMinute` > 0 时，读段内按指数分布的风险停下（每分钟 h；50 分钟的读段 × `longReadingHazardMultiplier`，
///   状态差 × `badStateHazardMultiplier`）。停在读段内：有效分钟 = 停止时刻、没读到走动段开始；读了 ≥ 10 分钟的给一次会话结束的自评
///  （只进敏感性分析）；会话就此结束，之后的读段没开始。没停：读满、读到走动段开始（有提示决定时），直到预定的 R 段读完。
/// - **应答**：被抽中提示、读到走动段开始的单元以 `responseProbability`（状态差时 `badStateResponseProbability`）应答（走动段开始后
///   1 分钟的一键自评）；没应答的最后一段在走动段里用结束弹层自评（`.sessionEnd`，只进敏感性分析），其余没有自评。
struct ExperimentSimulator {
    enum Outcome: Sendable {
        case rating
        case heartRate
    }

    struct Configuration: Sendable {
        var seed: UInt64
        var outcome: Outcome = .rating
        var baseline: Double = 3
        var walkEffect: Double = 0
        var intervalEffect: Double = 0
        var interactionEffect: Double = 0
        /// 从第 `fromDay` 天（含）起走动效应换成 `effect`（非平稳测试）；nil = 全程 `walkEffect`。
        var lateWalkEffect: (fromDay: Int, effect: Double)?
        var tierEffect: Double = 0
        var firstShift: Double = 0
        var daySD: Double = 0.5
        var dayAR: Double = 0.3
        var noiseSD: Double = 0.85
        var readingsPerSession: ClosedRange<Int> = 2...4
        var sessionProbability: Double = 0.85
        /// 给了就只在这些日开会话（覆盖 `sessionProbability`）。
        var sessionDays: Set<Int>?
        /// 每个周期各自以此概率带 TRAINING、LATE（WEEKEND 按星期：日序号 mod 7 ∈ {4, 5}）。
        var labelProbability: Double = 0.25
        var factorModes: [ExperimentFactor: FactorMode] = [:]
        /// 奇数场会话改用的因子模式（固定因子测试）；nil = 全部用 `factorModes`。
        var alternateFactorModes: [ExperimentFactor: FactorMode]?
        /// 读段内每分钟的停止风险（阶段 7 Task 9；0 = 不按风险停，只读满预定的 R 段）。
        var stopHazardPerMinute: Double = 0
        /// 50 分钟读段（间隔因子的低水平）的风险倍数。
        var longReadingHazardMultiplier: Double = 1
        /// 状态差（s < 0）时的风险倍数。
        var badStateHazardMultiplier: Double = 1
        /// 被提示后的应答率：状态好 / 状态差；1 = 必应答（不抽签）。
        var responseProbability: Double = 1
        var badStateResponseProbability: Double = 1

        init(seed: UInt64) {
            self.seed = seed
        }
    }

    struct Simulation: Sendable {
        var units: [ExperimentUnit]
        var dayIndex: [String: Int]
        var dayLabels: [String: Set<ContextLabel>]
        var morningDeviation: [String: Double]
        var nextCycleDeviation: [String: Double]
        /// 模拟到的日数（最后一日序号 + 1）。
        var days: Int

        func inputs(acuteCandidateCycles: Set<String> = [], alcoholAnswers: [String: Bool]? = nil) -> AnalysisInputs {
            AnalysisInputs(
                units: units,
                dayLabels: dayLabels,
                acuteCandidateCycles: acuteCandidateCycles,
                nextCycleDeviation: nextCycleDeviation,
                morningDeviation: morningDeviation,
                alcoholAnswers: alcoholAnswers,
                unitDayIndex: dayIndex
            )
        }
    }

    static func cycleID(day: Int) -> String {
        "sim-\(day)"
    }

    private static let tiers: [StatusTier?] = [.go, .steady, .care, .recover, nil]

    /// 模拟到至少 `outcomeUnits` 个有结局的合格单元（最后一场会话照常读完），或满 `days` 天，先到者为止。两者至少给一个。
    static func run(_ config: Configuration, outcomeUnits: Int = .max, days maximumDays: Int = .max) -> Simulation {
        precondition(outcomeUnits < .max || maximumDays < .max, "至少给一个停止条件")
        var rng = SimulationRNG(seed: config.seed)
        var simulation = Simulation(units: [], dayIndex: [:], dayLabels: [:], morningDeviation: [:], nextCycleDeviation: [:], days: 0)
        var withOutcome = 0
        var sessionCounter = 0
        var dayEffect = 0.0
        var day = 0
        while day < maximumDays && withOutcome < outcomeUnits {
            let innovation = rng.gaussian()
            dayEffect = day == 0
                ? config.daySD * innovation
                : config.dayAR * dayEffect + (1 - config.dayAR * config.dayAR).squareRoot() * config.daySD * innovation
            let cycle = cycleID(day: day)
            simulation.morningDeviation[cycle] = 0.05 * rng.gaussian()
            simulation.nextCycleDeviation[cycle] = 0.05 * rng.gaussian()
            var labels: Set<ContextLabel> = []
            if [4, 5].contains(day % 7) { labels.insert(.weekend) }
            if rng.uniform() < config.labelProbability { labels.insert(.training) }
            if rng.uniform() < config.labelProbability { labels.insert(.late) }
            simulation.dayLabels[cycle] = labels
            let tier = tiers[rng.integer(below: tiers.count)]
            let rest = [5, 6].contains(day % 7)
            let drawn = rng.uniform()
            let hasSession = config.sessionDays.map { $0.contains(day) } ?? (drawn < config.sessionProbability)
            if hasSession {
                sessionCounter += 1
                let modes = sessionCounter % 2 == 1 ? (config.alternateFactorModes ?? config.factorModes) : config.factorModes
                let context = ExperimentContext(
                    enabled: true, seed: config.seed, kind: .reading, statusTier: tier, acuteCandidateActive: false,
                    userOverride: nil, explicitRhythm: nil, tableRhythm: Rhythm.standard(for: tier), factorModes: modes,
                    cycleID: cycle, dayLabels: labels, isRestDay: rest
                )
                let start = ExperimentFixture.start.addingTimeInterval(Double(day) * 86_400)
                let plan = ExperimentPlanner.plan(sessionID: ExperimentFixture.sessionID(sessionCounter), start: start, context: context)
                let span = config.readingsPerSession.upperBound - config.readingsPerSession.lowerBound + 1
                let readings = config.readingsPerSession.lowerBound + rng.integer(below: span)
                var stopped = false
                for (k, planned) in plan.units.enumerated() {
                    var unit = planned
                    simulation.dayIndex[unit.unitID] = day
                    unit.truncatedByTimeout = false
                    let length = unit.plannedEnd.timeIntervalSince(unit.plannedStart) / 60
                    guard !stopped, k < readings, length >= Double(ExperimentConstants.minimumEligibleReadingMinutes) else {
                        unit.effectiveMinutes = 0
                        unit.readingCompleted = false
                        simulation.units.append(unit)
                        continue
                    }
                    let walk: Double = k >= 1 && unit.walkBeforeMinutes == ExperimentConstants.walkMinutes.high ? 1 : 0
                    let interval: Double = unit.assignedReadingMinutes == ExperimentConstants.readingMinutes.high ? 1 : 0
                    let walkEffect = config.lateWalkEffect.map { day >= $0.fromDay ? $0.effect : config.walkEffect } ?? config.walkEffect
                    let noise = rng.gaussian()
                    let latent = config.baseline
                        + walkEffect * walk + config.intervalEffect * interval + config.interactionEffect * walk * interval
                        + config.tierEffect * ExperimentConstants.Analysis.tierCode(tier)
                        + (k == 0 ? config.firstShift : 0)
                        + dayEffect + config.noiseSD * noise
                    let badState = dayEffect + config.noiseSD * noise < 0
                    let value = Int(min(5, max(1, latent.rounded())))
                    if config.stopHazardPerMinute > 0 {
                        var rate = config.stopHazardPerMinute
                        if unit.assignedReadingMinutes == ExperimentConstants.readingMinutes.low { rate *= config.longReadingHazardMultiplier }
                        if badState { rate *= config.badStateHazardMultiplier }
                        let stopMinute = -log(1 - rng.uniform()) / rate
                        if stopMinute < length {
                            // 停在读段内：没读到走动段开始，会话结束；读够 10 分钟的给一次会话结束的自评（敏感性分析）。
                            unit.effectiveMinutes = stopMinute
                            unit.readingCompleted = false
                            if config.outcome == .rating, stopMinute >= Double(ExperimentConstants.minimumEligibleReadingMinutes) {
                                unit.recordRating(value, source: .sessionEnd, at: unit.plannedStart.addingTimeInterval(stopMinute * 60), delayMinutes: 0)
                            }
                            stopped = true
                            simulation.units.append(unit)
                            continue
                        }
                    }
                    unit.effectiveMinutes = length
                    unit.readingCompleted = unit.promptDecision != nil
                    switch config.outcome {
                    case .rating:
                        if let prompt = unit.promptDecision, prompt.prompted {
                            let probability = badState ? config.badStateResponseProbability : config.responseProbability
                            if probability >= 1 || rng.uniform() < probability {
                                unit.recordRating(value, source: .segmentPrompt, at: prompt.walkStart.addingTimeInterval(60), delayMinutes: 1)
                            } else if k == readings - 1 {
                                unit.recordRating(value, source: .sessionEnd, at: prompt.walkStart.addingTimeInterval(120), delayMinutes: 2)
                            }
                        } else {
                            unit.recordRating(value, source: .sessionEnd, at: unit.plannedEnd, delayMinutes: 0)
                        }
                        if unit.answeredPrompt { withOutcome += 1 }
                    case .heartRate:
                        unit.hrElevationBPM = latent
                        unit.hrCoverage = 1
                        withOutcome += 1
                    }
                    simulation.units.append(unit)
                }
            }
            day += 1
        }
        simulation.days = day
        return simulation
    }
}
