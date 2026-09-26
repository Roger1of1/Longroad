import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

/// 裁定 R-F3 的回放工具：ln rMSSD 慢波动空跑（`HRVWander`）、逐日的专用滤波器斜率（`HRVTrendSample`）与网格的离线重评
///（`HRVTrendReevaluation`、`HRVTuningTally`）。离线重评与引擎逐位一致、网格的「生产设定」与主回放的各张表同一口径，
/// 是第 15 节网格可信的前提。
@Suite("R-F3：ln rMSSD 慢波动空跑与网格的离线重评")
struct HRVTuningTests {

    private static let seed: UInt64 = 20_260_923
    private static let simulations = 200

    // MARK: - 慢波动

    @Test("慢波动只在两个慢波动口径上有；生产与另三种口径的观测逐位不变，慢波动口径只多了 ln rMSSD 上的那一项")
    func wanderOnlyTouchesLnRMSSD() throws {
        let user = SyntheticUser.generate(populationSeed: Self.seed, userIndex: 0, dayRange: 200...200)
        for data in [ReplayScenario.DataVariant.production, .unroundedRHR, .legacyAppleWindows, .noiseOnly] {
            #expect(HRVWander.values(for: user, data: data) == nil)
        }
        let production = PhysiologyModel.observe(user: user, effects: [], data: .production)
        for shape in HRVWander.Shape.allCases {
            let wander = HRVWander.generate(for: user, shape: shape)
            #expect(HRVWander.values(for: user, data: shape.dataVariant) == wander.values)
            let observed = PhysiologyModel.observe(user: user, effects: [], data: shape.dataVariant)
            #expect(observed.count == production.count)
            for (night, pair) in zip(observed, production).enumerated() {
                let (withWander, base) = pair
                #expect(abs(log(withWander.hrvRMSSD) - log(base.hrvRMSSD) - wander.values[night]) < 1e-12)
                #expect(withWander.restingHeartRate == base.restingHeartRate && withWander.steps == base.steps)
                #expect(withWander.isRecorded == base.isRecorded && withWander.totalSleepMinutes == base.totalSleepMinutes)
            }
        }
    }

    @Test("慢波动的参数在任务书的范围里、确定性；周 AR(1) 的节点间线性、8 周前后差的 SD 与 amplitude·√(2(1 − φ⁸)) 同量级")
    func wanderParameters() {
        var ar1Changes: [Double] = []
        var expected: [Double] = []
        for index in 0..<20 {
            let user = SyntheticUser.generate(populationSeed: Self.seed, userIndex: index, dayRange: 730...730)
            let ar1 = HRVWander.generate(for: user, shape: .weeklyAR1)
            #expect(ar1 == HRVWander.generate(for: user, shape: .weeklyAR1))
            #expect(ar1.amplitude >= 0.03 && ar1.amplitude < 0.05)
            #expect(ar1.timescale >= 0.72 && ar1.timescale < 0.85)
            #expect(ar1.values.count == 730)
            // 节点之间线性：一周内相邻两夜的差相同。
            for week in 0..<5 {
                let base = week * 7
                let step = ar1.values[base + 1] - ar1.values[base]
                for night in (base + 1)..<(base + 6) {
                    #expect(abs(ar1.values[night + 1] - ar1.values[night] - step) < 1e-12)
                }
            }
            let tally = HRVWanderTally(wander: ar1)
            ar1Changes.append(tally.eightWeekChangeSD ?? 0)
            expected.append(ar1.amplitude * (2 * (1 - pow(ar1.timescale, 8))).squareRoot())

            let sine = HRVWander.generate(for: user, shape: .sinusoid)
            #expect(sine.amplitude == ar1.amplitude, "两种形状从同一条流的开头取数：振幅是同一个数")
            #expect(sine.timescale >= 42 && sine.timescale < 84)
            #expect(sine.values.allSatisfy { abs($0) <= sine.amplitude + 1e-15 })
        }
        // 人群平均：实现的 8 周前后差 SD 与理论值差不到三成（单人 2 年的抽样误差大，只比平均）。
        let realized = ar1Changes.reduce(0, +) / Double(ar1Changes.count)
        let theory = expected.reduce(0, +) / Double(expected.count)
        #expect(abs(realized / theory - 1) < 0.3, "实现 \(realized)，理论 \(theory)")
    }

    // MARK: - 离线重评 = 引擎

    /// 一个用户的 ln rMSSD 较快下降注入（−0.24 / 8 周）：约 390 夜、长期层第 182 天起激活，下降在第 250 ± 14 夜开始。
    private static let declineUser = SyntheticUser.generate(populationSeed: seed, userIndex: 1, dayRange: 390...390)

    @Test("离线重评与引擎逐日相同：生产设定、放宽的设定（节拍 7、80%、只 MCID）与另一折扣（0.99）各跑一次引擎，按同一设定离线重评",
          arguments: [
              LongTermTrendSettings.production,
              LongTermTrendSettings(trendDiscount: 0.97, credibleLevel: 0.80, evaluationIntervalDays: 7, magnitudeGate: .mcidOnly),
              LongTermTrendSettings(trendDiscount: 0.99, credibleLevel: 0.85, evaluationIntervalDays: 14, magnitudeGate: .mdcAndMCID),
          ])
    func reevaluationMatchesEngine(settings: LongTermTrendSettings) throws {
        let user = Self.declineUser
        var memo = CalibrationMemo()
        // 急性层取 A3 之前的设定（`.legacy`）：本测试核的是长期层离线重评，与急性设定无关；这位用户的「放宽设定有加评发现」
        // 是在 2.11.0 的急性层上挑的夹具（2.14.0 的急性层让这次下降里的冻结日变了，加评发现落在别处）。
        let trace = UserReplay.run(
            user: user, scenario: .hrvFastDecline, effects: EffectSchedule.effects(for: .hrvFastDecline, user: user),
            calibrationSimulations: Self.simulations, memo: &memo, longTermTrend: settings, tuning: .legacy
        )
        let sampled = trace.days.filter { $0.hrvTrend != nil }
        #expect(sampled.count == trace.days.filter(\.layers.longTerm).count, "长期层激活的每一天都有样本")
        #expect(!sampled.isEmpty)
        var engineFindings = 0
        for day in trace.days {
            let engine = day.longTermFindings.filter { $0.key == .lnRMSSD }
            let offline = HRVTrendReevaluation.finding(on: day, settings: settings).map { [$0] } ?? []
            #expect(engine == offline, "第 \(day.row) 天：引擎 \(engine)，离线 \(offline)")
            engineFindings += engine.count
        }
        if settings.evaluationIntervalDays == 7 {
            #expect(engineFindings > 0, "放宽的设定在这次下降上应当报（否则本测试没有牙齿）")
            // 加评日：距上次整体评估 7、14、21 天的日子也评了（另三个特征不评）。
            let interim = trace.days.filter { day in
                day.hrvTrend.map { $0.daysSinceLayerEvaluation > 0 } ?? false
                    && !day.longTermFindings.filter { $0.key == .lnRMSSD }.isEmpty
            }
            #expect(!interim.isEmpty)
            #expect(interim.allSatisfy { day in day.longTermFindings.allSatisfy { $0.key == .lnRMSSD } })
        }
        // 另三个特征的长期发现与日常输出不随设定变：与生产设定的轨迹逐日相同。
        var productionMemo = CalibrationMemo()
        let reference = UserReplay.run(
            user: user, scenario: .hrvFastDecline, effects: EffectSchedule.effects(for: .hrvFastDecline, user: user),
            calibrationSimulations: Self.simulations, memo: &productionMemo, tuning: .legacy
        )
        for (mine, theirs) in zip(trace.days, reference.days) {
            #expect(mine.longTermFindings.filter { $0.key != .lnRMSSD } == theirs.longTermFindings.filter { $0.key != .lnRMSSD })
            #expect(mine.cusumIsRed == theirs.cusumIsRed && mine.band == theirs.band && mine.behaviorFindings == theirs.behaviorFindings)
            #expect(mine.lnRMSSDDeviation == theirs.lnRMSSDDeviation && mine.rhrLevel == theirs.rhrLevel)
        }
    }

    // MARK: - 网格

    @Test("网格：主网格 5 折扣 × 3 可信水平 × 3 节拍 × 2 幅度门 = 90 个，加密 20 个，共 110 个、互不相同、有序；含 2.11.0 与生产设定")
    func gridShape() {
        let grid = HRVTuningGrid.full
        #expect(HRVTuningGrid.main.count == 90 && HRVTuningGrid.refinement.count == 20 && grid.count == 110)
        #expect(Set(grid).count == 110)
        #expect(grid == grid.sorted())
        #expect(grid.contains(.rulingF2) && grid.contains(.production))
        #expect(ReplayConfiguration.rf3.hrvTuningGrid == grid && ReplayConfiguration.rf3.population == .phase6)
        #expect(ReplayConfiguration.rf3.scenarios.contains(ReplayScenario(effects: .none, data: .hrvWander)))
        // 阶段 7 的完整版不再跑网格（裁定 R-P7-42），慢波动空跑照留。
        #expect(ReplayConfiguration.full.hrvTuningGrid.isEmpty)
        #expect(ReplayConfiguration.full.scenarios.contains(ReplayScenario(effects: .none, data: .hrvWander)))
    }

    /// 两个用户、约 390 夜：空跑、月尺度慢波动空跑、缓慢下降；网格取生产设定、同折扣的另一设定、2.11.0 与另一折扣（走重跑路径）。
    /// 阶段 6 人群（网格是第 15 节 R-F3 的工具，`--preset rf3` 用它）。
    private static let gridConfiguration = ReplayConfiguration(
        populationSeeds: [seed], usersPerSeed: 2, dayRange: 390...395, calibrationSimulations: simulations,
        scenarios: [.null, ReplayScenario(effects: .none, data: .hrvWander), .hrvDecline],
        hrvTuningGrid: [
            .production, .rulingF2,
            LongTermTrendSettings(
                trendDiscount: LongTermTrendSettings.production.trendDiscount, credibleLevel: 0.80, evaluationIntervalDays: 7,
                magnitudeGate: .mcidOnly
            ),
            LongTermTrendSettings(trendDiscount: 0.96, credibleLevel: 0.90, evaluationIntervalDays: 28, magnitudeGate: .mdcAndMCID),
        ],
        population: .phase6
    )

    @Test("网格的生产设定与主回放同一口径：ln rMSSD 空跑发现、含误报的周、红色事件、缓慢下降的检出与背景逐项相同；离线与引擎不一致 0 天")
    func productionGridPointMatchesMainTables() throws {
        let results = ReplayLab.runSequentially(Self.gridConfiguration)
        let tally = results.hrvTuning(.production)
        let null = results.nullTally()
        let lnFindings = [false, true].map { null.longTermFindings[LongTermCategory(key: .lnRMSSD, isImprovement: $0)] ?? 0 }
        #expect(tally.nulls[.production]?.total == lnFindings.reduce(0, +))
        #expect(tally.nulls[.production]?.longTermDays == null.longTermDays)
        #expect(tally.otherLongTermFindings == null.longTermTotal - lnFindings.reduce(0, +))
        #expect(tally.findingWeeks == null.findingWeeks)
        #expect(tally.redEvents == null.redEvents && tally.cusumDays == null.cusumDays && tally.behaviorDays == null.behaviorDays)
        let wanderNull = results.nullTally(ReplayScenario(effects: .none, data: .hrvWander))
        let wanderLn = [false, true].map { wanderNull.longTermFindings[LongTermCategory(key: .lnRMSSD, isImprovement: $0)] ?? 0 }
        #expect(tally.nulls[.hrvWander]?.total == wanderLn.reduce(0, +))

        let outcomes = results.effectOutcomes.filter { $0.kind == .hrvDecline }
        let detection = try #require(tally.detections[.hrvDecline])
        #expect(detection.total == outcomes.count && detection.total > 0)
        #expect(detection.detected == outcomes.filter(\.detected).count)
        #expect(detection.backgroundHits == outcomes.filter(\.backgroundHit).count)
        #expect(detection.delays.sorted() == outcomes.compactMap(\.delay).sorted())

        // 每个折扣的引擎设定上都比过（生产折扣 + 0.96 两个），且没有不一致。
        let compared = results.configuration.hrvTuningGrid.map { results.hrvTuning($0) }
        #expect(compared.reduce(0) { $0 + $1.engineComparedDays } > 0)
        #expect(compared.reduce(0) { $0 + $1.engineMismatches } == 0)
        #expect(results.hrvTuning(HRVTuningGrid.runSettings(trendDiscount: 0.96)).engineComparedDays > 0)
        // 与设定无关的量在所有网格点上相同。
        for settings in results.configuration.hrvTuningGrid {
            let other = results.hrvTuning(settings)
            #expect(other.redEvents == tally.redEvents && other.otherLongTermFindings == tally.otherLongTermFindings)
            #expect(other.nulls[.production]?.longTermDays == tally.nulls[.production]?.longTermDays)
        }

        let report = ReplayReport.markdown(results, command: "test", section: .hrvTuning)
        #expect(report.contains("### 15.U. ln rMSSD 慢波动空跑") && report.contains("### 15.V. 长期层 ln rMSSD 的网格"))
        #expect(report.contains("不一致 0 天"))
    }

    @Test("周报去重口径：同方向 56 天内的第二条不计，超过 56 天或反方向照计")
    func digestDeduplication() {
        func event(_ row: Int, improving: Bool = false) -> DetectionEvent {
            DetectionEvent(row: row, night: row, key: .lnRMSSD, isImprovement: improving)
        }
        #expect(HRVTuningTally.digestDeduplicatedCount([]) == 0)
        #expect(HRVTuningTally.digestDeduplicatedCount([event(200), event(214), event(256)]) == 1)
        #expect(HRVTuningTally.digestDeduplicatedCount([event(200), event(257)]) == 2)
        #expect(HRVTuningTally.digestDeduplicatedCount([event(200), event(214, improving: true)]) == 2)
        // 被去掉的那条不重置时钟：200 计、240 不计、270 离 200 已 70 天，计。
        #expect(HRVTuningTally.digestDeduplicatedCount([event(200), event(240), event(270)]) == 2)
    }
}
