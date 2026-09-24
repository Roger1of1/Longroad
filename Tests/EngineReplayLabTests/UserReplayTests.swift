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

    /// 确认层的门经过两次采纳，生产引擎必须逐夜复现最后采纳的那个实验室变体。变体按报告里的写法构造（字面量 2 与开关，
    /// 不引用引擎常量），所以引擎常量或实现任何一边走样都会在这里翻红。
    /// - 2.2.0：报告第 8 节 H / K 表的「次要通道门 z ≥ 2」（控制者 2026-09-24 采纳）；
    /// - 2.3.0：第 9.4 节的候选「门 + 热夜皮温不算」——急性层判为 R4 热夜的那一夜皮温不算门证据（控制者 2026-09-24 裁定采纳）。
    @Test("采纳的确认层门（2.3.0）：生产引擎的红色夜与实验室「门 z ≥ 2 + 热夜皮温不算」逐夜相同；热夜排除与门本身都确实挡下过确认")
    func productionGateMatchesAdoptedLabVariant() {
        let adopted = CUSUMVariant(name: "门 + 热夜皮温不算", secondaryGateZ: 2, excludesHotNightSkinTemp: true)
        let previous = CUSUMVariant(name: "次要通道门 z ≥ 2", secondaryGateZ: 2)
        var reds = 0
        var hotNightWithheldTraces = 0
        var gateWithheldTraces = 0
        for (_, trace) in Self.traces {
            let engine = trace.days.filter(\.cusumIsRed).map(\.row)
            #expect(adopted.redRows(in: trace.days) == engine, "\(trace.scenario.title)")
            reds += engine.count
            if previous.redRows(in: trace.days) != engine {
                hotNightWithheldTraces += 1
            }
            if CUSUMVariant.ungated.redRows(in: trace.days) != engine {
                gateWithheldTraces += 1
            }
        }
        #expect(reds > 5)
        // 不是空测：有轨迹上 2.2.0 的门（热夜皮温也算）会多报，也有轨迹上「无门」会多报。
        #expect(hotNightWithheldTraces > 0)
        #expect(gateWithheldTraces > 2)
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

    /// 控制者 2026-09-24 采纳的另一半是报告 J / K 表里的「去掉月份项」：它现在就是 `BehaviorVariant.current`（开关随月份项删除）。
    /// 两边共用 `BehaviorTrendTest.evaluate`，所以这里另用教科书闭式（斜率 = Sxy / Sxx）独立重算每条发现的斜率：
    /// 引擎的回归若还带任何月份项，斜率就对不上（8 周 = 56 天，窗必然跨月）。
    @Test("采纳的行为层（去掉月份项）：生产引擎的发现与实验室变体逐周相同；每条斜率 = 最近 8 周的简单线性回归 Sxy / Sxx")
    func productionBehaviorMatchesAdoptedLabVariant() {
        var findings = 0
        for (_, trace) in Self.traces {
            let engine = trace.days.flatMap { day in day.behaviorFindings.map { (row: day.row, finding: $0) } }
            let offline = BehaviorVariant.current.events(rows: trace.rows, days: trace.days)
            #expect(offline.map { "\($0.row)-\($0.key.rawValue)" } == engine.map { "\($0.row)-\($0.finding.key.rawValue)" })
            for (row, finding) in engine {
                let calendar = Calendar.deterministic(offset: trace.rows[row].timezoneOffset)
                let weekly = BehaviorVariant.current.latestWeeks(
                    key: finding.key, rows: trace.rows, before: row, calendar: calendar
                )
                #expect(weekly.count == finding.weeks)
                let xMean = Double(weekly.count - 1) / 2
                let yMean = weekly.map(\.value).reduce(0, +) / Double(weekly.count)
                var sxy = 0.0
                var sxx = 0.0
                for (index, week) in weekly.enumerated() {
                    sxy += (Double(index) - xMean) * (week.value - yMean)
                    sxx += (Double(index) - xMean) * (Double(index) - xMean)
                }
                let slope = sxy / sxx
                #expect(abs(slope - finding.slopePerWeek) <= 1e-6 * max(1, abs(slope)), "第 \(row) 行 \(finding.key)")
                findings += 1
            }
        }
        #expect(findings > 3)
    }

    @Test("行为层变体的红色屏蔽可以换成给定的红色：不给跟引擎，给引擎的红色结果相同，给空集只会多出发现")
    func behaviorSuppressionFollowsSuppliedReds() {
        var extra = 0
        for (_, trace) in Self.traces {
            let engineReds = Set(trace.days.filter(\.cusumIsRed).map(\.row))
            let byDefault = BehaviorVariant.current.events(rows: trace.rows, days: trace.days)
            #expect(BehaviorVariant.current.events(rows: trace.rows, days: trace.days, redRows: engineReds) == byDefault)
            let unsuppressed = BehaviorVariant.current.events(rows: trace.rows, days: trace.days, redRows: [])
            #expect(byDefault.allSatisfy(unsuppressed.contains))
            extra += unsuppressed.count - byDefault.count
        }
        // 屏蔽在这批轨迹上确实挡掉过发现（否则下面组合的测试量不出接线错误）。
        #expect(extra > 0)
    }

    /// 候选组合的确认层变体改了红色，行为层「红色后 14 天屏蔽」必须跟着组合自己的红色走，不能沿用引擎的红色。
    /// 用一个永不报红的确认层变体：组合的误报周与检出应与「完全不屏蔽」的离线重评相同。
    @Test("候选组合的行为层屏蔽跟随组合自己的红色，而不是引擎的红色")
    func bundleSuppressionFollowsBundleReds() throws {
        let silent = ReplayBundle(
            name: "永不报红", acute: CUSUMVariant(name: "永不报红", thresholdScale: 1e9), behavior: .current
        )
        for index in 0..<4 {
            let group = Self.traces.filter { $0.user.traits.userIndex == index }
            let user = try #require(group.first?.user)
            let traces = Dictionary(uniqueKeysWithValues: group.map { ($0.trace.scenario, $0.trace) })
            let null = try #require(traces[.null])
            let tally = try #require(
                ReplayLab.bundles(
                    traces: traces, nullTrace: null, nullTally: NullTally(trace: null, user: user), user: user, catalog: [silent]
                )[silent]
            )
            #expect(tally.redEvents == 0)
            func week(_ night: Int) -> Int { (user.nights[night].dayNumber + 3) / 7 }
            let longTermWeeks = null.days.filter { !$0.longTermFindings.isEmpty }.map { week($0.night) }
            let behaviorWeeks = BehaviorVariant.current.events(rows: null.rows, days: null.days, redRows: []).map { week($0.night) }
            #expect(tally.findingWeeks == Set(longTermWeeks + behaviorWeeks).count)

            let slow = try #require(traces[.slow(.large)])
            let events = BehaviorVariant.current.events(rows: slow.rows, days: slow.days, redRows: [])
            for effect in slow.effects {
                let kind = EffectEvaluator.kind(of: effect)
                guard kind == .stepsDecline || kind == .sleepIrregularity else { continue }
                let expected = EffectEvaluator.delay(
                    eventNights: DetectionEvent.nights(for: kind, in: events), window: EffectEvaluator.window(of: effect)
                )
                let delays = tally.detections[EffectGroup(kind: kind, scenario: .slow(.large))]?.delays ?? []
                #expect(delays == (expected.map { [$0] } ?? []))
            }
        }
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
