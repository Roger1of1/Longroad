import Foundation
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// 回放框架对引擎的保真：逐日轨迹 = 一次 `replay`；离线重算的「现行」变体与引擎逐位一致。
/// 这些相等是反事实表格可信的前提——变体之间的差别只能来自被改的那一项。
///
/// 慢测试门控（`TestSupport.SlowTests`）：整个套件共用一份夹具，夹具的人数随模式变、断言不变——默认套件只用 3 号用户
///（有经期记录的女性：2.7.0 时她的睡眠 RHR 停摆，R4-5-2 的回归必须在默认套件里）；`DV_SLOW_TESTS=1` 用全部 4 个。
@Suite("UserReplay：轨迹与引擎一致，离线重算的现行规则与引擎逐位一致")
struct UserReplayTests {

    private static let seed: UInt64 = 20_260_923
    /// 测试校准预算（R-2-4）：只影响 h 的抽样误差，不影响这里的相等断言。
    private static let simulations = 300
    private static let days = 560
    /// 夹具用户的下标：默认 [3]，全量模式 [0, 1, 2, 3]。
    private static let userIndices: [Int] = SlowTests.scale(quick: [3], full: [0, 1, 2, 3])

    /// 夹具用户 × 空跑 / 急性注入 / 大幅度慢变化 / 缓慢 RHR 上升，整个套件共用一份（引擎只跑一次）；连同每个用户跑完四个场景后的
    /// 校准备忘。备忘给同一用户的冻结上限变体续用：上限只改 DLM，确认层的残差与 φ 不变，AR(1) 校准全部命中——与
    /// `ReplayLab.freezeCapVariants` 同一做法，结果逐位相同（`CalibrationMemoTests`），只省掉重复的模拟。
    private static let fixture: (traces: [(user: SyntheticUser, trace: UserRunTrace)], memos: [Int: CalibrationMemo]) = {
        var traces: [(user: SyntheticUser, trace: UserRunTrace)] = []
        var memos: [Int: CalibrationMemo] = [:]
        for index in userIndices {
            let user = SyntheticUser.generate(populationSeed: seed, userIndex: index, dayRange: days...days)
            var memo = CalibrationMemo()
            for scenario in [ReplayScenario.null, .acute, .slow(.large), .restingHeartRateRise] {
                let trace = UserReplay.run(
                    user: user, scenario: scenario, effects: EffectSchedule.effects(for: scenario, user: user),
                    calibrationSimulations: simulations, memo: &memo
                )
                traces.append((user, trace))
            }
            memos[index] = memo
        }
        return (traces, memos)
    }()
    private static var traces: [(user: SyntheticUser, trace: UserRunTrace)] { fixture.traces }

    /// 生产引擎的冻结上限：报告第 11 节回放后控制者裁定 R4-5-1 采纳的 L = 28 天。写字面量，不引用引擎常量。
    private static let productionCap = LevelFreezeCapVariant(capDays: 28)
    /// 冻结上限变体 L = 10 天：同样的夹具用户，冻结上限影响的三个场景（`ReplayLab.freezeCapScenarios`）。
    private static let capTen = LevelFreezeCapVariant(capDays: 10)
    private static let capTenTraces: [(user: SyntheticUser, trace: UserRunTrace)] = userIndices.flatMap { index in
        let user = SyntheticUser.generate(populationSeed: seed, userIndex: index, dayRange: days...days)
        var memo = fixture.memos[index] ?? CalibrationMemo()
        return ReplayLab.freezeCapScenarios.map { scenario in
            let trace = UserReplay.run(
                user: user, scenario: scenario, effects: EffectSchedule.effects(for: scenario, user: user),
                calibrationSimulations: simulations, memo: &memo, freezeCap: capTen
            )
            return (user, trace)
        }
    }

    @Test("逐日推进的轨迹与一次全量 replay 的输出逐日相同（整段一个锚点时；阶段 7 的逐日锚点见下一条）")
    func traceMatchesReplay() throws {
        let (user, fixture) = try #require(Self.traces.first { $0.trace.scenario == .acute })
        // 夹具用户是有经期记录的女性：阶段 7 人群里她的锚点逐日在变（全量 replay 只能拿一个锚点），这里用全知锚点单跑一次急性注入。
        var memo = CalibrationMemo()
        let trace = fixture.anchorChanges == 0
            ? fixture
            : UserReplay.run(
                user: user, scenario: .acute, effects: fixture.effects, calibrationSimulations: Self.simulations, memo: &memo,
                anchors: .fixed(user.anchor)
            )
        #expect(trace.anchorChanges == 0)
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

    @Test("生产引擎与实验室逐夜对拍照绿（阶段 7 人群的新成分：夏令时、晚间咖啡因、晚锻炼、高原跨时区）：逐日轨迹 = 一次全量 replay；新成分确实改了观测")
    func phaseSevenLifestyleTraceMatchesReplay() throws {
        let candidates = (0..<40).lazy.map { SyntheticUser.generate(populationSeed: Self.seed, userIndex: $0, dayRange: 420...420) }
        let found = candidates.first { user in
            user.traits.sex == .male && user.traits.observesDST && AltitudeTrip.trips(for: user).contains { $0.timezoneShiftHours != 0 }
        }
        let user = try #require(found)
        let effects = EffectSchedule.effects(for: .altitudeTrips, user: user)
        var memo = CalibrationMemo()
        let trace = UserReplay.run(
            user: user, scenario: .altitudeTrips, effects: effects, calibrationSimulations: Self.simulations, memo: &memo
        )
        let seed = ReplaySeed.derive(population: Self.seed, user: user.traits.userIndex, stream: .engine)
        let replay = EngineRunner.replay(rows: trace.rows, profile: user.profile, seed: seed, calibrationSimulations: Self.simulations)
        #expect(replay.outputs.count == trace.days.count)
        for (output, day) in zip(replay.outputs, trace.days) {
            #expect(output.cusumIsRed == day.cusumIsRed && output.cusumStatistic == day.cusumStatistic)
            #expect(output.labels == day.labels && output.acuteIsYellow == day.isYellow)
            #expect(output.longTermFindings == day.longTermFindings && output.behaviorFindings == day.behaviorFindings)
        }
        // 新成分确实进了观测：与阶段 6 口径（没有这些成分）逐夜比较，有不同的夜；且只在有成分的夜不同。
        let lifestyle = try #require(LifestyleNightEffects.of(user: user))
        let with = PhysiologyModel.observe(user: user, effects: [], data: .production, lifestyle: lifestyle)
        let without = PhysiologyModel.observe(user: user, effects: [], data: .production, lifestyle: nil)
        let touched = user.nights.indices.filter {
            lifestyle.totalSleepMinutes[$0] != 0 || lifestyle.lnRMSSD[$0] != 0 || lifestyle.restingHeartRate[$0] != 0
        }
        #expect(!touched.isEmpty)
        for night in user.nights.indices where !touched.contains(night) {
            #expect(with[night] == without[night])
        }
        #expect(touched.contains { with[$0] != without[$0] })
    }

    @Test("生产引擎与实验室逐夜对拍（阶段 7 逐日锚点）：每天引擎看到的 LUTEAL = 当天锚点下生产序列器打的标签；没有锚点的用户与全知跑逐位相同")
    func perDayAnchorsFollowEngineServiceSemantics() throws {
        let tracked = Self.traces.first { $0.trace.scenario == .null && $0.user.traits.menstrual?.isTracked == true }
        let (user, trace) = try #require(tracked)
        #expect(user.traits.population == .phase7)
        #expect(trace.anchorChanges > 5)
        // 每一天引擎看到的 LUTEAL = 当天的锚点下生产序列器打的标签（行里的标签，外加急性层当夜追加的不含 LUTEAL）。
        let schedule = user.anchorSchedule
        let records = RecordAssembler.assemble(user: user, observations: PhysiologyModel.observe(user: user, effects: []))
        let labeler = UserReplay.RowLabeler(records: records)
        var cached: (anchor: MenstrualAnchor?, rows: [FeatureRow])?
        var lutealDays = 0
        for day in trace.days {
            let anchor = schedule.anchor(night: day.night, nights: user.nights)
            let rows = cached.flatMap { $0.anchor == anchor ? $0.rows : nil } ?? labeler.rows(anchor: anchor)
            cached = (anchor, rows)
            #expect(day.labels.contains(.luteal) == rows[day.row].labels.contains(.luteal), "第 \(day.row) 行")
            if day.labels.contains(.luteal) { lutealDays += 1 }
        }
        #expect(lutealDays > 0)
        // 男性：整段没有锚点，逐日锚点的跑法与全知跑法逐位相同。
        let candidates = (0..<20).lazy.map {
            SyntheticUser.generate(populationSeed: Self.seed, userIndex: $0, dayRange: 150...150)
        }
        let firstMale = candidates.first { $0.traits.sex == .male }
        let male = try #require(firstMale)
        var memoA = CalibrationMemo()
        var memoB = CalibrationMemo()
        let a = UserReplay.run(user: male, scenario: .null, effects: [], calibrationSimulations: 100, memo: &memoA)
        let b = UserReplay.run(user: male, scenario: .null, effects: [], calibrationSimulations: 100, memo: &memoB, anchors: .fixed(nil))
        #expect(a == b && a.anchorChanges == 0)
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
        // 每个夹具用户的空跑约 440 个有残差的夜：门槛按人数算（全量 4 人即 500）。
        #expect(checked > 125 * Self.userIndices.count)
    }

    /// 阶段 7 Task 16：Z 表的网格按轨迹离线重算持续带；生产设定那一点必须与引擎的 `sustainedBand` 逐夜相同，(0, 1) 必须与逐日 `band`
    /// 逐夜相同——否则网格行与生产、与「现行」就不是同一个东西。另核两件事：持续带从不在逐日带不可评估的日子有值；滞回确实动过档
    ///（生产不是 (0, 1) 时），离线重算不是在比较两份一样的序列。
    @Test("采纳的持续带（2.13.0）：生产引擎的 sustainedBand 与实验室离线重算的生产设定逐夜相同；(0, 1) 与逐日带逐夜相同；生产档 = 结算的档")
    func productionSustainedBandMatchesLabVariant() {
        var evaluable = 0
        var differing = 0
        for (_, trace) in Self.traces {
            let offline = TierPolicyVariant.sustainedBands(days: trace.days, settings: .production)
            #expect(offline == trace.days.map(\.sustainedBand))
            #expect(TierPolicyVariant.sustainedBands(days: trace.days, settings: .noHysteresis) == trace.days.map(\.band))
            #expect(TierPolicyVariant.production.tiers(days: trace.days) == trace.days.map(\.productionTier))
            for day in trace.days {
                #expect((day.sustainedBand == .unavailable) == (day.band == .unavailable))
                if day.band != .unavailable { evaluable += 1 }
                if day.sustainedBand != day.band { differing += 1 }
            }
        }
        #expect(evaluable > 300 * Self.userIndices.count)
        #expect((differing > 0) == (SustainedBandSettings.production != .noHysteresis))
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
        // 不是空测：有轨迹上 2.2.0 的门（热夜皮温也算）会多报，也有轨迹上「无门」会多报。阶段 7 人群里默认套件唯一的 3 号用户
        // 没有「热夜皮温单独开门」的夜（她的周期换成了 Bull 口径），这一条只在全量夹具（4 人）里核；规则本身由 `CUSUMVariantTests`
        // 的手搭轨迹钉住（「R4 热夜：现行（2.3.0）不让急性层判为热夜的那一夜皮温开门，2.2.0 的门让」）。
        #expect(hotNightWithheldTraces >= SlowTests.scale(quick: 0, full: 1))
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
        for index in Self.userIndices {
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
                guard let kind = EffectEvaluator.kind(of: effect), kind == .stepsDecline || kind == .sleepIrregularity else { continue }
                let expected = EffectEvaluator.delay(
                    eventNights: DetectionEvent.nights(for: kind, in: events), window: EffectEvaluator.window(of: effect)
                )
                let delays = tally.detections[EffectGroup(kind: kind, scenario: .slow(.large))]?.delays ?? []
                #expect(delays == (expected.map { [$0] } ?? []))
            }
        }
    }

    // MARK: - 冻结上限（R4-5-1）

    private func productionTrace(user: SyntheticUser, scenario: ReplayScenario) -> UserRunTrace? {
        Self.traces.first { $0.user == user && $0.trace.scenario == scenario }?.trace
    }

    /// 采纳的冻结上限（ModelEngine 2.7.0）：生产引擎必须逐夜复现报告里的那个实验室变体。变体按报告写法构造（L 字面量 28），
    /// 引擎常量或 `EngineRunner` 默认任何一边走样都会在这里翻红；「∞」一行在同一批轨迹上确实不同（上限在这里起过作用）。
    @Test("采纳的冻结上限（2.7.0）：生产引擎的逐日轨迹与实验室变体「L = 28 天」整段逐位相同（空跑与缓慢 RHR 上升）；L = ∞ 的冻结日在这批轨迹上不同")
    func productionMatchesAdoptedFreezeCapVariant() throws {
        let adopted = LevelFreezeCapVariant(capDays: 28)
        var bindingTraces = 0
        for index in Self.userIndices {
            let user = SyntheticUser.generate(populationSeed: Self.seed, userIndex: index, dayRange: Self.days...Self.days)
            var memo = Self.fixture.memos[index] ?? CalibrationMemo()
            for scenario in [ReplayScenario.null, .restingHeartRateRise] {
                let lab = UserReplay.run(
                    user: user, scenario: scenario, effects: EffectSchedule.effects(for: scenario, user: user),
                    calibrationSimulations: Self.simulations, memo: &memo, freezeCap: adopted
                )
                let production = try #require(productionTrace(user: user, scenario: scenario))
                #expect(lab == production, "用户 \(index) \(scenario.title)")
                if LevelFreezeCapVariant(capDays: nil).frozenDays(in: production.days) != adopted.frozenDays(in: production.days) {
                    bindingTraces += 1
                }
            }
        }
        #expect(bindingTraces > 0)
    }

    @Test("冻结上限变体（L = 10）只改 DLM：确认层统计量、红色、急性判定、标签、次要通道 z、行为层与生产引擎逐夜相同；水平确实不同")
    func freezeCapLeavesDetectionUntouched() throws {
        var levelDiffers = 0
        for (user, variant) in Self.capTenTraces {
            let production = try #require(productionTrace(user: user, scenario: variant.scenario))
            #expect(variant.rows == production.rows)
            #expect(variant.days.map(\.cusumStatistic) == production.days.map(\.cusumStatistic), "\(variant.scenario.title)")
            #expect(variant.days.map(\.cusumIsRed) == production.days.map(\.cusumIsRed))
            #expect(variant.days.map(\.acute) == production.days.map(\.acute))
            #expect(variant.days.map(\.labels) == production.days.map(\.labels))
            #expect(variant.days.map(\.respiratoryZ) == production.days.map(\.respiratoryZ))
            #expect(variant.days.map(\.skinTempZ) == production.days.map(\.skinTempZ))
            #expect(variant.days.map(\.behaviorFindings) == production.days.map(\.behaviorFindings))
            #expect(variant.finalRelabels == production.finalRelabels)
            if variant.days.map(\.rhrLevel) != production.days.map(\.rhrLevel) {
                levelDiffers += 1
            }
        }
        #expect(levelDiffers > 0)
    }

    /// SpO2 只有水平块（G = I、无回归）：冻结日（`.regressionOnly` 退化为不更新）水平与前一日逐位相同；有观测、不冻结、没有 TRAVEL
    ///（`.none`）的日子水平必然移动。所以在「当夜有 SpO2 观测且没有 TRAVEL」的夜上，「水平与前一日相同」就是引擎当天的冻结信号——
    /// 与实验室按轨迹独立重算的冻结日逐夜对照，核对 `LevelFreezeCapVariant.frozenDays` 的规则就是引擎的规则。
    /// 唯一要跳过的是 δ_level 选定日的次日（首个打分日 + 85）：选定日第 6 步之后换入了影子的状态，次日的「前一日水平」是旧主滤波器的。
    @Test("实验室按轨迹重算的冻结日与引擎逐夜一致：SpO2 水平与前一日相同 ⟺ 该 L 下冻结（L = 10 与生产引擎两种）；本段超过 10 天而解冻的夜确实出现过")
    func labFrozenDaysMatchEngine() {
        var checked = 0
        var released = 0
        let runs = Self.capTenTraces.map { (Self.capTen, $0.trace) } + Self.traces.map { (Self.productionCap, $0.trace) }
        for (variant, trace) in runs {
            let frozen = variant.frozenDays(in: trace.days)
            let streaks = LevelFreezeCapVariant.positiveStreaks(in: trace.days)
            let swapDay = trace.rows.firstIndex(where: \.isScored).map {
                $0 + EngineParameters.FeatureModel.reselectionDaysAfterFirstScored + 1
            }
            for t in 1..<trace.days.count where t != swapDay {
                let row = trace.rows[t]
                guard row.isScored, row.spo2 != nil, !trace.days[t].labels.contains(.travel),
                      let level = trace.days[t].spo2Level, let previous = trace.days[t - 1].spo2Level
                else { continue }
                #expect((level == previous) == frozen[t], "\(variant.name) \(trace.scenario.title) 第 \(t) 天")
                checked += 1
                if variant.capDays != nil, trace.days[t].cusumStatistic > 0, trace.days[t].layers.acuteCUSUM,
                   streaks[t] > variant.capDays ?? .max {
                    released += 1
                }
            }
        }
        // 每个夹具用户约 3,400 个可核对的夜（七条轨迹）：门槛按人数算（全量 4 人即 5,000）。
        #expect(checked > 1_250 * Self.userIndices.count)
        #expect(released > 20)
    }

    @Test("FreezeCapTally：感染检出与引擎现行的效应结果相同（红色逐夜相同）；空跑的段长与 L 无关；缓慢 RHR 上升在每个夹具用户上都注入了；水平抬高只收数值完好的用户")
    func freezeCapTallyMatchesEffectOutcomes() throws {
        for index in Self.userIndices {
            let group = Self.capTenTraces.filter { $0.user.traits.userIndex == index }
            let user = try #require(group.first?.user)
            let traces = Dictionary(uniqueKeysWithValues: group.map { ($0.trace.scenario, $0.trace) })
            let tally = FreezeCapTally(variant: Self.capTen, traces: traces, user: user)
            let acute = try #require(productionTrace(user: user, scenario: .acute))
            let null = try #require(productionTrace(user: user, scenario: .null))
            let outcomes = EffectEvaluator.outcomes(trace: acute, nullTrace: null, cohort: user.traits.cohort)
                .filter { $0.kind == .infection }
            let infection = try #require(tally.detections[EffectGroup(kind: .infection, scenario: .acute)])
            #expect(infection.total == outcomes.count && infection.total > 0)
            #expect(infection.delays == outcomes.compactMap(\.delay))
            #expect(infection.backgroundHits == outcomes.filter(\.backgroundHit).count)
            #expect(tally.streakLengths == LevelFreezeCapVariant.streakLengths(in: null.days))
            #expect(tally.null.redEvents == NullTally(trace: null, user: user).redEvents)
            #expect(tally.detections[EffectGroup(kind: .restingHeartRateRise, scenario: .restingHeartRateRise)]?.total == 1)
            // 水平抬高只收空跑与急性注入的睡眠 RHR 都数值完好的用户：完好则每簇一个峰值，否则一个不记。
            let intact = [ReplayScenario.null, .acute].allSatisfy { traces[$0].map(FreezeCapTally.isRHRIntact) ?? false }
            #expect(tally.infectionLevelPeaks.count == (intact ? outcomes.count : 0))
            #expect(tally.nullNonFiniteUsers == (traces[.null].map(FreezeCapTally.isRHRIntact) == true ? 0 : 1))
            #expect(tally.frozenDays <= tally.positiveDays)
        }
    }

    // MARK: - DLM 数值完好（R4-5-2）

    @Test("FeatureOutage 是第 11.3 节的口径：睡眠 RHR 失效 ⟺ 某天没有 rhrLevel（FreezeCapTally.isRHRIntact 为假），缺席天数逐条相同")
    func featureOutageMatchesSection11Criterion() {
        for (_, trace) in Self.traces + Self.capTenTraces {
            let outage = FeatureOutage(trace: trace)
            #expect(outage.engineDays == trace.days.count)
            #expect(outage.failedUsers(.sleepRHR) == (FreezeCapTally.isRHRIntact(trace) ? 0 : 1))
            #expect((outage.daysWithoutOutput[.sleepRHR] ?? 0) == trace.days.filter { $0.rhrLevel == nil }.count)
            #expect((outage.daysWithoutOutput[.spo2] ?? 0) == trace.days.filter { $0.spo2Level == nil }.count)
        }
    }

    /// 2.7.0 在这批夹具上：3 号用户（有经期记录的女性）的睡眠 RHR 在空跑第 159 天步前协方差已不正定（第一个回归系数的方差为负），
    /// 此后该特征天天被 R-2-2 拒掉（第 11.3 节）。R4-5-2 的限制增益 Joseph 形式保证正定，所有轨迹每天都有全部特征的输出。
    @Test("R4-5-2：夹具用户（全量 4 个）× 4 个场景的生产引擎轨迹与 L = 10 的变体轨迹，每天 11 个特征都有 DLM 输出（2.7.0 的 3 号用户睡眠 RHR 自第 159 天起停摆）")
    func everyFeatureHasOutputEveryDay() {
        for (user, trace) in Self.traces + Self.capTenTraces {
            let failed = trace.days.filter { !$0.featuresWithoutOutput.isEmpty }
            #expect(failed.isEmpty, """
                用户 \(user.traits.userIndex)·\(trace.scenario.title)：\(failed.count) 天有特征没有输出，\
                首日第 \(failed.first?.row ?? -1) 行 \(failed.first.map { $0.featuresWithoutOutput.map(\.rawValue).sorted() } ?? [])
                """)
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
