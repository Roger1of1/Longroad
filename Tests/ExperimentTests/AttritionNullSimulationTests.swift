import Foundation
import Testing
import TestSupport
@testable import Experiment

/// 臂依赖停止与应答的零假设模拟（阶段 7 计划 Task 9，预注册；裁定 R-P7-10、R-P7-11）：证明 Task 8 的主分析集 + 有效性门 + 本任务的四态，
/// 在「停在哪依赖臂」时不产生假结论；等价态可达、不误判真效应。
///
/// **数据**：`ExperimentSimulator`（生产的计划器抽臂与提示决定，π = 1；每日 85% 概率一场会话、预定读 2–4 段；日效应 AR(1) φ = 0.3、
/// SD 0.5，单元噪声 SD 0.85 → 潜变量 SD ≈ 0.99；自评 = 潜变量四舍五入截到 1–5）加停止与应答模型。**状态** = 本读段的潜在状态
/// s = u_d + σ_ε·z（与结局同一个 z），s < 0 为「状态差」。停止风险的基线 h ∈ {0.005, 0.01, 0.02, 0.03} / 分钟（裁定 R-P7-B9）：
/// 1,000 条的完整版逐个网格点断言，缩小版用 `stressHazard`。
///
/// **`rhythm-2x2-v2`** (25 December 2026; `docs/plans/2026-12-25-focus-first-stretch.md`, section 5, written before it was run): a
/// session's first stretch is not drawn, so the comparison learns from the second stretch on. At the harsh end of the grid few sessions
/// outlive their first stretch, no factor reaches 60 units within the year, and nothing is ever claimed. The checks on the check (enough
/// looks that can speak; the gate blocks the reading length, and its states say so) are asked for up to `largestSpeakingHazard`; the
/// bound on false verdicts holds at every point.
///
/// **看点**：生产的周分析口径——第 56、63、…、364 天各算一次（只用那天之前的单元，与周任务相同；主结局的四态与敏感性分析走
/// `ExperimentAnalyzer.analyze` 同一条路径：建行、有效性门、拟合、近 4 周、四态），一年期限内。
/// **假结论** = 某个看点上某因子的四态为 helps 或 noDifferenceOrHarm（大概没差别在零效应下是正确结论）。「有门」= 生产的四态；
/// 「无门」= 同一估计、同一衰减判定，只去掉有效性门（`state(…, attrition: nil, …)`）；「旧口径」= 敏感性分析（合格的任何自评，
/// `analysis-v1`）的方向不是「不明」的比例——审计第 6 项的碰撞因子偏倚在它身上。
///
/// 1. 停止依赖臂、与状态无关（50 分钟读段 × 1.5）：有门与无门的假结论率都 ≤ α + 3 SE（主分析集在「只依赖臂」的停止下无偏）。
/// 2. 停止依赖臂 × 状态（状态差 × 2，50 分钟再 × 1.5）：**有门**假结论率 ≤ α + 3 SE；无门的率用 `Attachment` 记录（证明门有牙）。
/// 3. 应答依赖状态、与臂无关（状态差应答 0.5，否则 0.9）：假结论率 ≤ α + 3 SE（有效性门不挡，按臂的应答率相同）。
/// 4. 真效应 0.6 分（两因子）：任一看点判为「大概没差别」的比例 ≤ α（同样按 N 加 3 SE 的蒙特卡洛容差）。
/// 5. 真效应 0、σ ≈ 1：因子 n 首次到 365 时达到「大概没差别」的比例 ≥ 80%（缩小版按 N 放宽 3 SE）。
///
/// 规模：缩小版（默认套件）每种 12 条（模拟 5 为 20 条，h = `stressHazard`）；完整版（`.slowGate`）120 条、模拟 1、2 在 h = 0.01 与 0.02 上
///（约 2 分钟）；`DV_EXPERIMENT_MC_FULL=1` 时 1,000 条、模拟 1、2 跑满 h 的网格（约 20 分钟）。
/// 判据按实际条数：≤ α + 3·√(α(1−α)/N)（N = 12 → 0.239，120 → 0.110，1,000 → 0.071）。结果写进 `docs/replay-results.md`
/// 「实验：臂依赖停止的零假设模拟」。
@Suite("臂依赖停止与应答的零假设模拟（阶段 7 Task 9，预注册）")
struct AttritionNullSimulationTests {
    static let alpha = ExperimentConstants.Analysis.alpha
    /// 停止风险基线 h 的网格（裁定 R-P7-B9：计划只定了 ×1.5 与 ×2 两个倍数，没定基线）。完整版在每个网格点上都断言；缩小版用
    /// `stressHazard`——能说话的网格点里「无门」假结论率最高的一点（对门最苛刻，按最坏情形选、不是按过关选）。
    /// For `rhythm-2x2-v2` that is 0.01: 8.1% without the gate in simulation 2, against 5.6% at 0.005 (1,000 sequences, 25 December 2026).
    static let hazardGrid: [Double] = [0.005, 0.01, 0.02, 0.03]
    static let stressHazard = 0.01
    /// Up to here the comparison can speak within the year in simulations 1 and 2 (the type's note on `rhythm-2x2-v2`).
    static let largestSpeakingHazard = 0.01
    static var fullScaleMC: Bool {
        ProcessInfo.processInfo.environment["DV_EXPERIMENT_MC_FULL"] == "1"
    }
    /// 完整版跑哪些 h：120 条时取 0.01 与 0.02（约 2 分钟）；`DV_EXPERIMENT_MC_FULL=1`（1,000 条）跑满网格。
    static var fullHazards: [Double] {
        fullScaleMC ? hazardGrid : [0.01, 0.02]
    }
    static let horizonDays = 365
    static let lookDays = Array(stride(from: ExperimentConstants.Analysis.minimumClaimDays, to: horizonDays, by: 7))
    static let quickSequences = 12
    static var fullSequences: Int {
        fullScaleMC ? 1_000 : 120
    }

    enum Scenario: String, CaseIterable, Sendable {
        case armStopping
        case armStateStopping
        case stateResponse
        case trueEffect

        var seedBase: UInt64 {
            switch self {
            case .armStopping: 0x7A_0100_0000
            case .armStateStopping: 0x7A_0200_0000
            case .stateResponse: 0x7A_0300_0000
            case .trueEffect: 0x7A_0400_0000
            }
        }

        func configuration(seed: UInt64, hazard: Double) -> ExperimentSimulator.Configuration {
            var config = ExperimentSimulator.Configuration(seed: seed)
            switch self {
            case .armStopping:
                config.stopHazardPerMinute = hazard
                config.longReadingHazardMultiplier = 1.5
            case .armStateStopping:
                config.stopHazardPerMinute = hazard
                config.longReadingHazardMultiplier = 1.5
                config.badStateHazardMultiplier = 2
            case .stateResponse:
                config.responseProbability = 0.9
                config.badStateResponseProbability = 0.5
            case .trueEffect:
                config.walkEffect = 0.6
                config.intervalEffect = 0.6
            }
            return config
        }
    }

    /// 一种情形在 N 条序列上的计数（每条序列每个因子至多计一次）。
    struct Tally: Sendable {
        var sequences = 0
        var gatedClaims: [ExperimentFactor: Int] = [:]
        var ungatedClaims: [ExperimentFactor: Int] = [:]
        var legacyDirections: [ExperimentFactor: Int] = [:]
        var equivalence: [ExperimentFactor: Int] = [:]
        var blockedAtLastLook: [ExperimentFactor: Int] = [:]
        /// 末看点上该因子能说话（n ≥ 60 且 ≥ 56 个日）的序列数，与其中四态是「还在观察（原因：完成或应答依赖臂）」的序列数：
        /// 门确实接进了四态（n 不到 60 时四态本来就是不带原因的「还在观察」，不数）。
        var speakingAtLastLook: [ExperimentFactor: Int] = [:]
        var attritionStateAtLastLook: [ExperimentFactor: Int] = [:]
        var completion: [ExperimentFactor: (high: Double, low: Double)] = [:]
        var response: [ExperimentFactor: (high: Double, low: Double)] = [:]
        var speakingLooks = 0

        func rate(_ counts: [ExperimentFactor: Int], _ factor: ExperimentFactor) -> Double {
            Double(counts[factor] ?? 0) / Double(max(sequences, 1))
        }
    }

    static func bound(_ level: Double, sequences: Int) -> Double {
        level + 3 * (level * (1 - level) / Double(sequences)).squareRoot()
    }

    static func isClaim(_ state: FactorState?) -> Bool {
        state == .helps || state == .noDifferenceOrHarm
    }

    /// 跑一种情形：每条序列一年，按周看（见类型注释）。
    static func run(_ scenario: Scenario, sequences: Int, hazard: Double = stressHazard) -> Tally {
        var tally = Tally(sequences: sequences)
        for sequence in 0..<sequences {
            let simulation = ExperimentSimulator.run(
                scenario.configuration(seed: scenario.seedBase &+ UInt64(sequence), hazard: hazard), days: horizonDays
            )
            var claimed: Set<ExperimentFactor> = []
            var claimedUngated: Set<ExperimentFactor> = []
            var legacy: Set<ExperimentFactor> = []
            var equivalent: Set<ExperimentFactor> = []
            var last: [ExperimentFactor: AttritionDiagnostics] = [:]
            var lastStates: [ExperimentFactor: FactorState] = [:]
            var lastSpeaking: Set<ExperimentFactor> = []
            for day in lookDays {
                var prefix = simulation
                prefix.units = simulation.units.filter { (simulation.dayIndex[$0.unitID] ?? .max) < day }
                let look = Self.look(prefix.inputs())
                last = look.attrition
                lastStates = look.rating?.analysis.states ?? [:]
                lastSpeaking = []
                for factor in ExperimentFactor.allCases {
                    let state = look.rating?.analysis.states[factor]
                    if isClaim(state) { claimed.insert(factor) }
                    if state == .probablyNoDifference { equivalent.insert(factor) }
                    let estimate = look.rating?.analysis.main[factor]
                    let days = look.rating?.fit.dayCount ?? 0
                    let ungated = ExperimentAnalyzer.state(
                        estimate: estimate, n: look.rating?.fit.nonzeroCount(.treatment(factor)) ?? 0, days: days, attrition: nil,
                        decaying: look.rating?.analysis.decaying[factor] == true
                    )
                    if isClaim(ungated) { claimedUngated.insert(factor) }
                    if let direction = look.sensitivity?.directions[factor], direction != .unclear { legacy.insert(factor) }
                    if let estimate, estimate.n >= ExperimentConstants.Analysis.displayThreshold,
                       days >= ExperimentConstants.Analysis.minimumClaimDays {
                        tally.speakingLooks += 1
                        lastSpeaking.insert(factor)
                    }
                }
            }
            for factor in claimed { tally.gatedClaims[factor, default: 0] += 1 }
            for factor in claimedUngated { tally.ungatedClaims[factor, default: 0] += 1 }
            for factor in legacy { tally.legacyDirections[factor, default: 0] += 1 }
            for factor in equivalent { tally.equivalence[factor, default: 0] += 1 }
            for factor in ExperimentFactor.allCases {
                if lastSpeaking.contains(factor) {
                    tally.speakingAtLastLook[factor, default: 0] += 1
                    if case .observing(_, _, .attrition?) = lastStates[factor] { tally.attritionStateAtLastLook[factor, default: 0] += 1 }
                }
                guard let diagnostics = last[factor] else { continue }
                if diagnostics.blocksConclusion { tally.blockedAtLastLook[factor, default: 0] += 1 }
                let weight = 1 / Double(sequences)
                let completion = tally.completion[factor] ?? (0, 0)
                tally.completion[factor] = (
                    completion.high + weight * (diagnostics.completionByArm.high.rate ?? 0),
                    completion.low + weight * (diagnostics.completionByArm.low.rate ?? 0)
                )
                let response = tally.response[factor] ?? (0, 0)
                tally.response[factor] = (
                    response.high + weight * (diagnostics.responseByArm.high.rate ?? 0),
                    response.low + weight * (diagnostics.responseByArm.low.rate ?? 0)
                )
            }
        }
        return tally
    }

    /// 一个周看点：与 `ExperimentAnalyzer.analyze` 同一条路径算主结局的四态（建行、有效性门、拟合、近 4 周、四态）与敏感性分析的方向；
    /// 省掉与四态无关的调节、心率与远端分析（它们不影响自评的态，只占时间）。
    static func look(_ inputs: AnalysisInputs) -> (
        rating: (analysis: OutcomeAnalysis, fit: CenteredRegression.Fit)?,
        sensitivity: OutcomeAnalysis?,
        attrition: [ExperimentFactor: AttritionDiagnostics]
    ) {
        let prepared = ExperimentAnalyzer.prepare(inputs)
        let attrition = ExperimentAnalyzer.attritionDiagnostics(prepared)
        let rating = ExperimentAnalyzer.outcomeAnalysis(
            .rating, rows: ExperimentAnalyzer.unitRows(prepared, outcome: .rating), columns: ExperimentAnalyzer.unitColumns,
            attrition: attrition
        )
        let sensitivity = ExperimentAnalyzer.outcomeAnalysis(
            .ratingSensitivity, rows: ExperimentAnalyzer.unitRows(prepared, outcome: .ratingSensitivity),
            columns: ExperimentAnalyzer.unitColumns
        )
        return (rating, sensitivity?.analysis, attrition)
    }

    /// 结果表（`Attachment`；`swift test --attachments-path <目录>` 时落盘）。
    static func report(_ scenario: Scenario, _ tally: Tally, hazard: Double) -> String {
        var lines = [
            "情形 \(scenario.rawValue)，h = \(hazard)，N = \(tally.sequences)，看点 = 第 56–364 天每周，界 α + 3 SE = \(bound(alpha, sequences: tally.sequences))，"
                + "每条序列能说话的（因子 × 看点）\(Double(tally.speakingLooks) / Double(max(tally.sequences, 1)))",
        ]
        for factor in ExperimentFactor.allCases {
            let completion = tally.completion[factor] ?? (0, 0)
            let response = tally.response[factor] ?? (0, 0)
            lines.append(
                "\(factor.rawValue)：假结论（有门）\(tally.rate(tally.gatedClaims, factor))，"
                    + "假结论（无门）\(tally.rate(tally.ungatedClaims, factor))，"
                    + "旧口径方向非不明 \(tally.rate(tally.legacyDirections, factor))，"
                    + "大概没差别 \(tally.rate(tally.equivalence, factor))，"
                    + "末看点门挡 \(tally.rate(tally.blockedAtLastLook, factor))（能说话的 \(tally.speakingAtLastLook[factor] ?? 0) 条里"
                    + "四态因门停在观察 \(tally.attritionStateAtLastLook[factor] ?? 0) 条），"
                    + "完成率 高 \(completion.high) / 低 \(completion.low)，应答率 高 \(response.high) / 低 \(response.low)"
            )
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - 模拟 1–3：假结论率

    static func checkNull(_ scenario: Scenario, sequences: Int, hazard: Double = stressHazard) {
        let tally = run(scenario, sequences: sequences, hazard: hazard)
        Attachment.record(report(scenario, tally, hazard: hazard), named: "attrition-null-\(scenario.rawValue)-h\(hazard)-\(sequences).txt")
        let limit = bound(alpha, sequences: sequences)
        // 能说话（n ≥ 60 且 ≥ 56 个日）的因子 × 看点：平均每条序列至少 5 个。`rhythm-2x2-v2`：更苛刻的 h 下会话多半撑不过第一段，不问这一条。
        let speaks = hazard <= largestSpeakingHazard
        if speaks {
            #expect(tally.speakingLooks >= sequences * 5, "能说话的看点太少：\(tally.speakingLooks)")
        }
        for factor in ExperimentFactor.allCases {
            let gated = tally.rate(tally.gatedClaims, factor)
            #expect(gated <= limit, "\(scenario.rawValue) · \(factor.rawValue)：有门假结论率 \(gated) > \(limit)")
            switch scenario {
            case .armStopping, .stateResponse:
                // 停止或应答只依赖臂、或只依赖状态：主分析集本身无偏，去掉门也不出假结论。
                let ungated = tally.rate(tally.ungatedClaims, factor)
                #expect(ungated <= limit, "\(scenario.rawValue) · \(factor.rawValue)：无门假结论率 \(ungated) > \(limit)")
            case .armStateStopping, .trueEffect:
                break
            }
        }
        switch scenario {
        case .armStopping, .armStateStopping:
            // 停止依赖读段长短：间隔因子按臂的完成率差得多，门在一年里挡下、四态停在「还在观察（attrition）」；走动因子不挡。
            if speaks {
                #expect(tally.rate(tally.blockedAtLastLook, .readingInterval) >= 0.9)
                let speaking = tally.speakingAtLastLook[.readingInterval] ?? 0
                #expect(speaking > 0 && Double(tally.attritionStateAtLastLook[.readingInterval] ?? 0) >= 0.9 * Double(speaking), "门接进了四态")
            }
            #expect(tally.rate(tally.blockedAtLastLook, .walkLength) <= limit)
        case .stateResponse:
            // 应答只依赖状态：两臂的应答率相同，门不挡。
            for factor in ExperimentFactor.allCases {
                #expect(tally.rate(tally.blockedAtLastLook, factor) <= limit)
            }
        case .trueEffect:
            break
        }
    }

    @Test("模拟 1（缩小版 12 条）：停止依赖臂、与状态无关 → 有门与无门的假结论率都 ≤ α + 3 SE")
    func armDependentStoppingQuick() {
        Self.checkNull(.armStopping, sequences: Self.quickSequences)
    }

    @Test("模拟 2（缩小版 12 条）：停止依赖臂 × 状态 → 有门的假结论率 ≤ α + 3 SE（无门的率进 Attachment）")
    func armAndStateDependentStoppingQuick() {
        Self.checkNull(.armStateStopping, sequences: Self.quickSequences)
    }

    @Test("模拟 3（缩小版 12 条）：应答依赖状态、与臂无关 → 假结论率 ≤ α + 3 SE、门不挡")
    func stateDependentResponseQuick() {
        Self.checkNull(.stateResponse, sequences: Self.quickSequences, hazard: 0)
    }

    // MARK: - 模拟 4：真效应不误判为「大概没差别」

    static func checkTrueEffect(sequences: Int) {
        let tally = run(.trueEffect, sequences: sequences)
        Attachment.record(report(.trueEffect, tally, hazard: 0), named: "attrition-null-trueEffect-\(sequences).txt")
        let limit = bound(alpha, sequences: sequences)
        for factor in ExperimentFactor.allCases {
            let rate = tally.rate(tally.equivalence, factor)
            #expect(rate <= limit, "\(factor.rawValue)：真效应 0.6 被判「大概没差别」的比例 \(rate) > \(limit)")
        }
    }

    @Test("模拟 4（缩小版 12 条）：真效应 0.6 分 → 任一看点判为「大概没差别」的比例 ≤ α + 3 SE")
    func trueEffectNotCalledEquivalentQuick() {
        Self.checkTrueEffect(sequences: Self.quickSequences)
    }

    // MARK: - 模拟 5：零效应下等价可达

    /// 因子 n 首次到 365 时的状态（生产的 `outcomeAnalysis`：同一估计、衰减、四态；没有停止与应答模型，门不挡）。
    /// 同时数「若衰减也挡等价」（计划原文的判定顺序）时还剩多少——裁定 R-P7-B7 的依据。
    static func equivalenceAt365(sequences: Int) -> (reached: [ExperimentFactor: Int], reachedIfDecayGated: [ExperimentFactor: Int]) {
        var reached: [ExperimentFactor: Int] = [:]
        var decayGated: [ExperimentFactor: Int] = [:]
        for sequence in 0..<sequences {
            let simulation = ExperimentSimulator.run(ExperimentSimulator.Configuration(seed: 0x7A_0500_0000 &+ UInt64(sequence)), outcomeUnits: 640)
            let rows = ExperimentAnalyzer.unitRows(ExperimentAnalyzer.prepare(simulation.inputs()), outcome: .rating)
            for factor in ExperimentFactor.allCases {
                var nonzero = 0
                var cut = rows.count
                for (index, row) in rows.enumerated() where row.treatment(factor) != 0 {
                    nonzero += 1
                    if nonzero == 365 {
                        cut = index + 1
                        break
                    }
                }
                guard nonzero == 365,
                      let analysis = ExperimentAnalyzer.outcomeAnalysis(.rating, rows: Array(rows.prefix(cut)), columns: ExperimentAnalyzer.unitColumns)?.analysis
                else { continue }
                if analysis.states[factor] == .probablyNoDifference {
                    reached[factor, default: 0] += 1
                    if analysis.decaying[factor] != true { decayGated[factor, default: 0] += 1 }
                }
            }
        }
        return (reached, decayGated)
    }

    static func checkEquivalenceReachable(sequences: Int) {
        let result = equivalenceAt365(sequences: sequences)
        let target = 0.8
        let floor = sequences >= 100 ? target : target - 3 * (target * (1 - target) / Double(sequences)).squareRoot()
        var lines = ["模拟 5：真效应 0、σ ≈ 1，因子 n = 365 时达到「大概没差别」的比例，N = \(sequences)，判据 ≥ \(floor)"]
        for factor in ExperimentFactor.allCases {
            let rate = Double(result.reached[factor] ?? 0) / Double(sequences)
            let gated = Double(result.reachedIfDecayGated[factor] ?? 0) / Double(sequences)
            lines.append("\(factor.rawValue)：\(rate)（若衰减也挡等价：\(gated)）")
            #expect(rate >= floor, "\(factor.rawValue)：n = 365 时达到等价的比例 \(rate) < \(floor)")
        }
        Attachment.record(lines.joined(separator: "\n"), named: "equivalence-reachability-\(sequences).txt")
    }

    @Test("模拟 5（缩小版 20 条）：真效应 0、σ ≈ 1 → 因子 n = 365 时达到「大概没差别」的比例 ≥ 80%（按 N 放宽 3 SE）")
    func equivalenceReachableQuick() {
        Self.checkEquivalenceReachable(sequences: 20)
    }

    // MARK: - 完整版

    /// One run of the full version. A case of its own for each, so that they can run side by side where tests may (`--parallel`).
    enum FullRun: Sendable, CustomTestStringConvertible {
        case null(Scenario, hazard: Double)
        case trueEffect
        case equivalence

        var testDescription: String {
            switch self {
            case .null(let scenario, let hazard): "\(scenario.rawValue), h \(hazard)"
            case .trueEffect: "trueEffect"
            case .equivalence: "equivalence at 365"
            }
        }
    }

    static var fullRuns: [FullRun] {
        fullHazards.flatMap { hazard in [FullRun.null(.armStopping, hazard: hazard), .null(.armStateStopping, hazard: hazard)] }
            + [.null(.stateResponse, hazard: 0), .trueEffect, .equivalence]
    }

    @Test(
        "完整版（120 条、模拟 1、2 在 h = 0.01 与 0.02 上；DV_EXPERIMENT_MC_FULL=1 时 1,000 条、h 跑满网格）：模拟 1–5 同一判据",
        .slowGate, arguments: fullRuns
    )
    func fullScale(run: FullRun) {
        let sequences = Self.fullSequences
        switch run {
        case .null(let scenario, let hazard): Self.checkNull(scenario, sequences: sequences, hazard: hazard)
        case .trueEffect: Self.checkTrueEffect(sequences: sequences)
        case .equivalence: Self.checkEquivalenceReachable(sequences: sequences)
        }
    }
}
