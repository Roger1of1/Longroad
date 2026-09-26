import Foundation
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// 缩小版回放（约 20 人年，规格 13 回放测试的常驻部分）：指标落在宽松区间内，框架与引擎的大毛病（全零、爆表、
/// 检出与背景分不开）会在这里暴露。完整版（约 300 人年、生产校准预算）是 `swift run -c release EngineReplayCLI`，
/// 结果在 `docs/replay-results.md`。
///
/// 慢测试门控（`TestSupport.SlowTests`）：约 20 人年的冒烟与四场景的确定性是完整版（`DV_SLOW_TESTS=1`）；默认套件各跑一个
/// 更小的配置（同一断言，只有随人数缩放的计数门槛按人数换算）。
@Suite("ReplayLab：缩小版回放、确定性、报告")
struct ReplayLabSmokeTests {

    /// 两个用户、短回放：只用来钉确定性（含冻结上限变体的引擎重跑与缓慢 RHR 上升场景）。
    private static let tiny = ReplayConfiguration(
        populationSeeds: [11, 12], usersPerSeed: 1, dayRange: 420...440, calibrationSimulations: 200,
        scenarios: [.null, .acute, .slow(.large), .restingHeartRateRise],
        levelFreezeCaps: [LevelFreezeCapVariant(capDays: 10), LevelFreezeCapVariant(capDays: nil)]
    )
    /// 确定性的缩小版：同样两个用户（并行与串行的调度才有得比）、同样两个冻结上限变体，只跑空跑、回放缩到约 100 夜
    ///（确认层第 56 个打分夜起激活，冻结上限的变体确实在跑）、校准预算减半。缓慢 RHR 上升要约 380 夜才放得下，这里没有它——
    /// 与它有关的断言在这里退化为 0 = 0，实质只在完整版里核。
    private static let tinyQuick = ReplayConfiguration(
        populationSeeds: [11, 12], usersPerSeed: 1, dayRange: 100...105, calibrationSimulations: 100,
        scenarios: [.null],
        levelFreezeCaps: [LevelFreezeCapVariant(capDays: 10), LevelFreezeCapVariant(capDays: nil)]
    )
    /// 冒烟的缩小版：`ReplayConfiguration.smoke` 的同一种子与场景，前 5 人 × 约 14 个月（约 6 人年），校准 200 条（R-2-4 的下限）：
    /// 放得下前两个感染簇、第一个疫苗簇与 VO2 下降（慢变化里的步数与作息要 500 夜以上，只在完整版里）。大幅度 VO2 下降的检出率
    /// 约 28%（回放报告第 12 节），这批人里 4 号检出——「至少有检出」这条靠它，人数少于 5 就没有。
    private static let smokeQuick = ReplayConfiguration(
        populationSeeds: ReplayConfiguration.smoke.populationSeeds, usersPerSeed: 5,
        dayRange: 420...440, calibrationSimulations: 200,
        scenarios: ReplayConfiguration.smoke.scenarios
    )

    @Test("缩小版：并行与串行逐位相同（两个用户、空跑、两个冻结上限变体）")
    func determinismQuick() async {
        await Self.checkDeterminism(Self.tinyQuick)
    }

    @Test("并行与串行逐位相同（两次独立运行、调度顺序不同）", .slowGate)
    func determinism() async {
        await Self.checkDeterminism(Self.tiny)
    }

    static func checkDeterminism(_ configuration: ReplayConfiguration) async {
        let parallel = await ReplayLab.run(configuration)
        let sequential = ReplayLab.runSequentially(configuration)
        #expect(parallel == sequential)
        #expect(!sequential.outcomes.isEmpty)
        // Z 表（阶段 7 Task 16）：每人每个取档规则一份，并行 = 串行（上面的整值相等已含它）；缓慢 RHR 上升在场时每人一段爬坡痕迹。
        #expect(sequential.outcomes.allSatisfy { Set($0.tierPolicies.keys) == Set(TierPolicyVariant.catalog) })
        #expect(parallel.tierPolicyNull(.production) == sequential.tierPolicyNull(.production))
        let expectedRamps = configuration.scenarios.contains(.restingHeartRateRise) ? sequential.outcomes.count : 0
        #expect(sequential.tierPolicyRamps(.production, kind: .restingHeartRateRise).count == expectedRamps)
        #expect(sequential.outcomes.allSatisfy { Set($0.freezeCapVariants.keys) == Set(configuration.levelFreezeCaps) })
        // 与 ∞ 成对：∞ 自己没有不一致格；别的 L 的「多检出 − 少检出」= 两边检出数之差。
        let unbounded = sequential.freezeCapVariant(LevelFreezeCapVariant(capDays: nil))
        let ten = sequential.freezeCapVariant(LevelFreezeCapVariant(capDays: 10))
        let rise = EffectGroup(kind: .restingHeartRateRise, scenario: .restingHeartRateRise)
        #expect(unbounded.riseGainedVersusUnbounded == 0 && unbounded.riseLostVersusUnbounded == 0)
        #expect(
            ten.riseGainedVersusUnbounded - ten.riseLostVersusUnbounded
                == (ten.detections[rise]?.detected ?? 0) - (unbounded.detections[rise]?.detected ?? 0)
        )
        // 缓慢 RHR 上升每人注入一次（配置里有这个场景时）。
        let expectedRises = configuration.scenarios.contains(.restingHeartRateRise)
            ? configuration.populationSeeds.count * configuration.usersPerSeed : 0
        #expect((ten.detections[rise]?.total ?? 0) == expectedRises)
        // 冻结上限的报告段只在配置了变体时出现。
        let report = ReplayReport.markdown(sequential, command: "test")
        #expect(report.contains("### 22.L. 反事实：确认层冻结上限") && report.contains("### 22.M. 冻结上限：急性期的基线保护"))
        #expect(report.contains("### 22.N. 冻结上限：睡眠 RHR 数值完好的用户"))
        #expect(report.contains("| L = 10 天 |") && report.contains("| L = ∞（2.6.0） |"))
        // 数值完好的计数（R4-5-2）：每个场景都有、每人一份。
        #expect(sequential.outcomes.allSatisfy { Set($0.featureOutages.keys) == Set(configuration.scenarios) })
        #expect(report.contains("### 22.O. DLM 数值完好"))
        // 坡度档与 D 的 HRV 来源（实地核对 1，R-F1）：每个空假设场景每人一份，P 表照样有。
        #expect(sequential.outcomes.allSatisfy { Set($0.slopeTiers.keys) == Set(configuration.scenarios.filter(\.isNull)) })
        #expect(report.contains("### 22.P. 一眼坡度的档位与动作 D 的 HRV 来源"))
        // 长期层 ln rMSSD（裁定 R-F2）：R 表的空跑误报率照样有；S、T 两表要急性注入 / ln rMSSD 注入场景，配置里有才出现。
        #expect(report.contains("### 22.R. 长期层 ln rMSSD（裁定 R-F2）"))
        #expect(report.contains("### 22.S.") == configuration.scenarios.contains(.acute))
    }

    @Test("冒烟的缩小版（5 人、约 6 人年）：各层误报率与检出率落在同样的宽松区间内")
    func smokeRunLandsInWideRangesQuick() async throws {
        try await Self.checkSmoke(Self.smokeQuick)
    }

    @Test("缩小版（约 20 人年）：各层误报率与检出率落在宽松区间内", .slowGate)
    func smokeRunLandsInWideRanges() async throws {
        try await Self.checkSmoke(.smoke)
    }

    /// 比率门槛与规模无关；人年与感染簇数按人数与回放长度换算（`ReplayConfiguration.smoke` 的 8 人 × 900–930 夜时即原来的
    /// 19–21.5 人年、≥ 20 簇：每人放得下 5 个感染锚点，门槛取一半）。
    static func checkSmoke(_ configuration: ReplayConfiguration) async throws {
        let results = await ReplayLab.run(configuration)
        let null = results.nullTally()
        let personYears = Double(null.days) / 365.25
        let users = Double(configuration.populationSeeds.count * configuration.usersPerSeed)
        #expect(personYears > users * Double(configuration.dayRange.lowerBound) / 365.25 * 0.96)
        #expect(personYears < users * Double(configuration.dayRange.upperBound) / 365.25 * 1.05)

        // 急性层：红色事件 1–12 / 激活人年；越阈段不少于红色事件（红色要先越阈）。
        let red = try #require(NullTally.rate(null.redEvents, perDays: null.cusumDays))
        #expect(red > 1 && red < 12)
        #expect(null.overThresholdEpisodes >= null.redEvents)
        #expect(null.reds >= null.redEvents)
        let yellow = try #require(NullTally.rate(null.yellowClusters, perDays: null.acuteRulesDays))
        #expect(yellow < 6)
        // 长期层与行为层。
        let longTerm = try #require(NullTally.rate(null.longTermTotal, perDays: null.longTermDays))
        #expect(longTerm < 4)
        let behavior = try #require(NullTally.rate(null.behaviorTotal, perDays: null.behaviorDays))
        #expect(behavior > 0.3 && behavior < 12)
        // SWC 日级触发：占激活日 10–40%。
        let kiviniemi = Double(null.kiviniemiDays) / Double(max(null.swcDays, 1))
        #expect(kiviniemi > 0.10 && kiviniemi < 0.40)

        // 感染：检出率明显高于同窗背景，延迟几夜。
        let infections = results.effectOutcomes.filter { $0.kind == .infection }
        let anchorsPerUser = EffectSchedule.infectionAnchors.filter { $0 + 30 < configuration.dayRange.lowerBound }.count
        #expect(Double(infections.count) >= 0.5 * Double(anchorsPerUser) * users)
        let detected = Double(infections.filter(\.detected).count) / Double(infections.count)
        let background = Double(infections.filter(\.backgroundHit).count) / Double(infections.count)
        #expect(detected > 0.35 && detected > background + 0.2)
        let delays = infections.compactMap(\.delay).sorted()
        #expect(!delays.isEmpty && delays[delays.count / 2] <= 6)
        // 大幅度 VO2 下降：至少有检出，空跑同窗基本不响。
        let vo2 = results.effectOutcomes.filter { $0.kind == .vo2MaxDecline }
        #expect(vo2.contains { $0.detected })
        #expect(vo2.filter(\.backgroundHit).count <= vo2.count / 4)

        // 反事实的「现行」就是引擎：与空跑的原始红色次数相同。
        #expect(results.acuteVariant(.current).nullEvents == null.reds)
        #expect(results.behaviorVariant(.current).nullEvents == null.behaviorTotal)
        #expect(results.longTermVariant(LongTermVariant(rule: .current)).nullEvents == null.longTermTotal)
        // 收紧的变体只会更少。
        for variant in LongTermVariant.catalog {
            #expect(results.longTermVariant(variant).nullEvents <= null.longTermTotal)
        }
        let stricter = try #require(CUSUMVariant.catalog.first { $0.thresholdScale == 1.5 })
        #expect(results.acuteVariant(stricter).nullEvents < null.reds)

        // 成因基线：残差夜远多于红色夜，红色夜本身也在残差夜里；诊断只对配置里有的空假设场景给出。
        let nights = results.nightAttributions
        #expect(nights.total > 10 * results.redAttributions.count)
        #expect(nights.drinking >= results.redAttributions.filter(\.drinking).count)
        #expect(results.diagnostics(.null)?.cleanSD != nil)
        #expect(results.diagnostics(ReplayScenario(effects: .none, data: .noiseOnly)) == nil)

        let report = ReplayReport.markdown(results, command: "test", section: .preAdoption)
        // 候选组合的「现行」就是结论表：红色事件与含误报周报与空跑合计相同。
        let currentBundle = try #require(ReplayBundle.catalog.first)
        #expect(results.bundle(currentBundle).redEvents == null.redEvents)
        #expect(results.bundle(currentBundle).reds == null.reds)
        #expect(results.bundle(currentBundle).findingWeeks == null.findingWeeks)

        for heading in ["### A.", "### B.", "### C.", "### D.", "### E.", "### F.", "### G.", "### H.", "### I.", "### J.", "### K."] {
            #expect(report.contains(heading))
        }
        #expect(report.contains("达标"))
        // 命令行写第 22 节（阶段 7 Task 16 起），小标题带「22.」前缀（留出种子「22h.」）；冻结的第 19 节（Task 14）带「19.」（「19h.」）；
        // 第 17 节是 T5 的跨源行（「17.」，`--cross-source`）、
        // 第 18 节是 T6 的 SRI 通道（「18.」，`--sri-only`）；
        // 冻结的第 16 节带「16.」（留出「16h.」）、
        // 第 15 节带「15.」、第 14 节带「14.」、第 13 节带「13.」、第 12 节带「12.」、第 11 节带「11.」、第 10 节带「10.」、第 9 节带「9.」、第 8 节不带前缀。
        let latest = ReplayReport.markdown(results, command: "test")
        #expect(latest.contains("### 22.A. 运行信息") && latest.contains("- 人群：阶段 7 人群"))
        #expect(
            !latest.contains("\n### A.") && !latest.contains("### 9.A.") && !latest.contains("### 10.A.") && !latest.contains("### 11.A.")
                && !latest.contains("### 12.A.") && !latest.contains("### 13.A.") && !latest.contains("### 14.A.")
                && !latest.contains("### 15.A.") && !latest.contains("### 16.A.") && !latest.contains("### 17.A.") && !latest.contains("### 18.A.")
                && !latest.contains("### 19.A.")
        )
        #expect(ReplayReport.markdown(results, command: "test", section: .p7Covariates).contains("### 19.A. 运行信息"))
        #expect(ReplayReport.markdown(results, command: "test", section: .p7HysteresisHoldout).contains("### 22h.A. 运行信息"))
        // Z 表（阶段 7 Task 16）：缩小版没有 ln rMSSD / RHR 注入，只有网格与 C5 的空跑列；生产那一点的空跑档位与 P 表同一份。
        #expect(latest.contains("### 22.Z. 坡度档稳定性") && latest.contains("### 22.Z.3 C5 联合解读变体") && !latest.contains("### 22.Z.2"))
        #expect(results.tierPolicyNull(.production).tierDays == results.slopeTiers(.null).tierDays)
        #expect(results.tierPolicyNull(.production).flips == results.slopeTiers(.null).flips)
        #expect(ReplayReport.markdown(results, command: "test", section: .p7Baseline).contains("### 16.A. 运行信息"))
        #expect(ReplayReport.markdown(results, command: "test", section: .p7CovariatesHoldout).contains("### 19h.A. 运行信息"))
        // AF 表（阶段 7 Task 14）：合计与逐人相加一致；「2.11.0 口径」= 现在 − 边缘化后才入的。
        #expect(latest.contains("### 22.AF. 协变量缺失的高斯边缘化"))
        let covariates = results.covariates(.null)
        #expect(covariates.engineDays == results.outcomes.compactMap { $0.covariates[.null]?.engineDays }.reduce(0, +))
        #expect(covariates.hrvUpdatesBefore + covariates.hrvMarginalizedUpdates == covariates.hrvUpdates)
        #expect(ReplayReport.markdown(results, command: "test", section: .hrvTuning).contains("### 15.A. 运行信息"))
        #expect(ReplayReport.markdown(results, command: "test", section: .p7BaselineHoldout).contains("### 16h.A. 运行信息"))
        #expect(ReplayReport.markdown(results, command: "test", section: .hrvLongTerm).contains("### 14.A. 运行信息"))
        #expect(ReplayReport.markdown(results, command: "test", section: .swcDailyRolling).contains("### 13.A. 运行信息"))
        #expect(ReplayReport.markdown(results, command: "test", section: .partialUpdateFix).contains("### 12.A. 运行信息"))
        #expect(ReplayReport.markdown(results, command: "test", section: .adopted).contains("### 9.A. 运行信息"))
        #expect(ReplayReport.markdown(results, command: "test", section: .r4Aligned).contains("### 10.A. 运行信息"))
        #expect(ReplayReport.markdown(results, command: "test", section: .freezeCap).contains("### 11.A. 运行信息"))
        // 缩小版不配冻结上限变体，报告没有 L、M 两段；数值完好的 O 表按场景给，照样有。
        #expect(ReplayConfiguration.smoke.levelFreezeCaps.isEmpty && !latest.contains("### 22.L."))
        #expect(latest.contains("### 22.O. DLM 数值完好"))
        // 缩小版没有 ln rMSSD 注入场景：P 表有、Q 表没有；R 表（空跑的 ln rMSSD 误报率）照样有，T 表的检出列为空。
        #expect(latest.contains("### 22.P. 一眼坡度的档位") && !latest.contains("### 22.Q."))
        #expect(latest.contains("### 22.R. 长期层 ln rMSSD") && latest.contains("### 22.T. 反事实：长期层 ln rMSSD"))
        // 缩小版不配网格（R-F3）：第 15 节的慢波动与网格表没有；U、V 两个字母归阶段 7 的 SRI 通道与月经周期表（计划第 6.1 节）。
        #expect(ReplayConfiguration.smoke.hrvTuningGrid.isEmpty && !latest.contains("ln rMSSD 慢波动空跑") && !latest.contains("的网格"))
        #expect(latest.contains("### 22.U. SRI 通道") && latest.contains("### 22.V. 月经周期"))
        // T 表「现行」与 R 表同一口径：空跑的 ln rMSSD 发现数相同。
        let current = results.hrvVariant(HRVLongTermVariant(rule: .current))
        let lnCategories = [LongTermCategory(key: .lnRMSSD, isImprovement: false), LongTermCategory(key: .lnRMSSD, isImprovement: true)]
        #expect(current.nullEvents == lnCategories.map { null.longTermFindings[$0] ?? 0 }.reduce(0, +))
        #expect(results.hrvLongTerm.null.worsening + results.hrvLongTerm.null.improving == current.nullEvents)
        #expect(results.featureOutage(.null).engineDays == results.outcomes.compactMap { $0.featureOutages[.null]?.engineDays }.reduce(0, +))
    }
}
