import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

/// 回放框架对引擎的保真：逐日轨迹 = 一次 `replay`；离线重算的「现行」变体与引擎逐位一致。
/// 这些相等是反事实表格可信的前提——变体之间的差别只能来自被改的那一项。
@Suite("UserReplay：轨迹与引擎一致，离线重算的现行规则与引擎逐位一致")
struct UserReplayTests {

    private static let seed: UInt64 = 20_260_923
    /// 测试校准预算（R-2-4）：只影响 h 的抽样误差，不影响这里的相等断言。
    private static let simulations = 300
    private static let days = 560

    /// 4 个用户 × 空跑 / 急性注入 / 大幅度慢变化，整个套件共用一份（引擎只跑一次）。
    private static let traces: [(user: SyntheticUser, trace: UserRunTrace)] = (0..<4).flatMap { index in
        let user = SyntheticUser.generate(populationSeed: seed, userIndex: index, dayRange: days...days)
        var memo = CalibrationMemo()
        return [ReplayScenario.null, .acute, .slow(.large)].map { scenario in
            let effects: [InjectedEffect]
            switch scenario.effects {
            case .none: effects = []
            case .acute: effects = EffectSchedule.acute(for: user)
            case .slow(let magnitude): effects = EffectSchedule.slow(for: user, magnitude: magnitude)
            }
            let trace = UserReplay.run(
                user: user, scenario: scenario, effects: effects, calibrationSimulations: simulations, memo: &memo
            )
            return (user, trace)
        }
    }

    @Test("逐日推进的轨迹与一次全量 replay 的输出逐日相同")
    func traceMatchesReplay() throws {
        let (user, trace) = try #require(Self.traces.first { $0.trace.scenario == .acute })
        let seed = ReplaySeed.derive(population: Self.seed, user: user.traits.userIndex, stream: .engine)
        let replay = EngineRunner.replay(
            rows: trace.rows, profile: user.profile, seed: seed, calibrationSimulations: Self.simulations, anchor: user.anchor
        )
        #expect(replay.outputs.count == trace.days.count)
        for (output, day) in zip(replay.outputs, trace.days) {
            #expect(output.cusumIsRed == day.cusumIsRed)
            #expect(output.cusumStatistic == day.cusumStatistic)
            #expect(output.acuteIsYellow == day.isYellow)
            #expect(output.labels == day.labels)
            #expect(output.longTermFindings == day.longTermFindings)
            #expect(output.behaviorFindings == day.behaviorFindings)
            #expect(output.kiviniemiTrigger == day.kiviniemiTrigger)
        }
        #expect(replay.snapshot.relabels == trace.finalRelabels)
    }

    @Test("DayTrace 的 RHR 中位数与 MAD 复原出引擎喂给确认层的残差")
    func baselineComponentsReproduceResidual() throws {
        var checked = 0
        for (_, trace) in Self.traces where trace.scenario == .null {
            for day in trace.days {
                guard let residual = day.cusumResidual else { continue }
                let x = try #require(day.rhr)
                let median = try #require(day.rhrMedian)
                let mad = try #require(day.rhrMAD)
                #expect((x - median) / (EngineParameters.Baseline.madToSigma * mad) == residual)
                checked += 1
            }
        }
        #expect(checked > 500)
    }

    @Test("CUSUMVariant.current 在全部轨迹上重算出与引擎相同的红色夜")
    func currentCUSUMVariantMatchesEngine() {
        var reds = 0
        for (_, trace) in Self.traces {
            let engine = trace.days.filter(\.cusumIsRed).map(\.row)
            #expect(CUSUMVariant.current.redRows(in: trace.days) == engine)
            reds += engine.count
        }
        #expect(reds > 5)
    }

    @Test("BehaviorVariant.current 按引擎节拍重评，发现（行、通道）与引擎逐条相同")
    func currentBehaviorVariantMatchesEngine() {
        var findings = 0
        for (_, trace) in Self.traces {
            let engine = trace.days.flatMap { day in day.behaviorFindings.map { "\(day.row)-\($0.key.rawValue)" } }
            let offline = BehaviorVariant.current.events(rows: trace.rows, days: trace.days).map { "\($0.row)-\($0.key.rawValue)" }
            #expect(offline == engine)
            findings += engine.count
        }
        #expect(findings > 3)
    }

    @Test("越阈判据与引擎一致：每个红色夜与它的前一个观测夜都越阈")
    func redNightsAreOverThreshold() {
        for (_, trace) in Self.traces {
            for day in trace.days where day.cusumIsRed {
                #expect(day.isOverThreshold)
                let previous = trace.days[..<day.row].last { $0.cusumResidual != nil }
                #expect(previous?.isOverThreshold == true)
            }
        }
    }
}
