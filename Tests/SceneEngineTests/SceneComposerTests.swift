import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

// MARK: - 常量表

@Suite("SceneConstants.Scene")
struct SceneConstantsTests {

    @Test("常量表逐条与规格 10.1 / 10.2 / 10.6 / 15、简报一致")
    func constantsMatchBrief() {
        typealias S = SceneConstants.Scene
        // The four kinds of slope (2 December 2026, D-UI-24): downhill, flat, uphill, very steep.
        #expect(S.Slope.downhillDegrees == -6)
        #expect(S.Slope.flatDegrees == 0)
        #expect(S.Slope.uphillDegrees == 11)
        #expect(S.Slope.steepDegrees == 18)

        #expect(S.Projection.minimumGap == 0.05)
        #expect(S.Projection.rateWindowMinutes == 120)

        #expect(S.SpiritByTier.go == Spirit(eyeBrightness: 1.0, headPitchDegrees: 8, footLift: 1.0, cadenceScale: 1.10))
        #expect(S.SpiritByTier.steady == Spirit(eyeBrightness: 0.8, headPitchDegrees: 3, footLift: 0.85, cadenceScale: 1.00))
        #expect(S.SpiritByTier.care == Spirit(eyeBrightness: 0.6, headPitchDegrees: -3, footLift: 0.6, cadenceScale: 0.90))
        #expect(S.SpiritByTier.recover == Spirit(eyeBrightness: 0.4, headPitchDegrees: -8, footLift: 0.4, cadenceScale: 0.80))

        #expect(S.Opacity.fullHalfWidth == 1.5)
        #expect(S.Opacity.minHalfWidth == 3.0)
        #expect(S.Opacity.floor == 0.7)
        #expect(S.Opacity.slope == 0.3)   // 裁定：规格原值 0.2 与「≥ 3 岁 0.7」矛盾

        #expect(S.ageLineDuration == 3)
        #expect(S.eveningEntryHour == 20)
        #expect(S.Subtitle.maxSmall(.zhHans) == 12 && S.Subtitle.maxSmall(.en) == 22)
        #expect(S.Subtitle.maxMedium(.zhHans) == 20 && S.Subtitle.maxMedium(.en) == 36)
        #expect(S.Timeline.maxEntries == 48)
    }
}

// MARK: - 坡度与精神头

@Suite("SlopeTier / SpiritMapper")
struct SlopeAndSpiritTests {

    @Test("The four kinds of slope (3.14.0): Go downhill, Steady flat, Care uphill, Recover very steep; a missing tier flat and dashed")
    func slopeTiers() {
        #expect(SlopeTier(tier: .go) == .go && SlopeTier.go.degrees == -6)
        #expect(SlopeTier(tier: .steady) == .steady && SlopeTier.steady.degrees == 0)
        #expect(SlopeTier(tier: .care) == .care && SlopeTier.care.degrees == 11)
        #expect(SlopeTier(tier: .recover) == .recover && SlopeTier.recover.degrees == 18)
        #expect(SlopeTier(tier: nil) == .steady)

        // Composed: a missing tier → Steady's flat ground + dashedGround; a tier → no dashes.
        let missing = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(statusTier: nil)))
        #expect(missing.slopeTier == .steady && missing.slopeDegrees == 0)
        #expect(missing.sketch.contains(.dashedGround))
        let recover = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(statusTier: .recover)))
        #expect(recover.slopeTier == .recover && recover.slopeDegrees == 18)
        #expect(!recover.sketch.contains(.dashedGround))
        let go = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(statusTier: .go)))
        #expect(go.slopeTier == .go && go.slopeDegrees == -6)
        // The raw values the stored snapshots carry are those of September 2026 (SlopeTier's type doc).
        #expect(SlopeTier.allCases.map(\.rawValue) == ["flat", "gentle", "uphill", "steep"])
        #expect(SlopeTier.allCases.map(\.degrees) == [-6, 0, 11, 18])
    }

    @Test("Legacy .morningTier policy (the fixtures' default): spirit four tiers and nil → Steady, from the same tier as the slope")
    func spiritTiers() {
        #expect(SpiritMapper.spirit(for: .go) == SceneConstants.Scene.SpiritByTier.go)
        #expect(SpiritMapper.spirit(for: .steady) == SceneConstants.Scene.SpiritByTier.steady)
        #expect(SpiritMapper.spirit(for: .care) == SceneConstants.Scene.SpiritByTier.care)
        #expect(SpiritMapper.spirit(for: .recover) == SceneConstants.Scene.SpiritByTier.recover)
        #expect(SpiritMapper.spirit(for: nil) == SceneConstants.Scene.SpiritByTier.steady)

        let recover = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(statusTier: .recover)))
        #expect(recover.spirit == SceneConstants.Scene.SpiritByTier.recover)
        // 临时结算把 Recover 档也压成 Steady（坡度同理）。
        let provisional = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(statusTier: .recover, isProvisional: true)))
        #expect(provisional.spirit == SceneConstants.Scene.SpiritByTier.steady)
        #expect(provisional.slopeTier == .steady)
    }
}

// MARK: - 位置与投影

@Suite("PositionMapper")
struct PositionMapperTests {

    @Test("位置公式黄金六点：睡够 0 / 4,000 / 6,000 / 8,000 / 10,000 步与短睡 0 步")
    func goldenPositions() {
        let slept = SceneFixtures.sleptLadder
        #expect(isApproximatelyEqual(PositionMapper.position(ladder: slept, steps: 0), 0.234, tolerance: 0.001))
        #expect(isApproximatelyEqual(PositionMapper.position(ladder: slept, steps: 4_000), 0.339, tolerance: 0.001))
        #expect(isApproximatelyEqual(PositionMapper.position(ladder: slept, steps: 6_000), 0.630, tolerance: 0.001))
        #expect(isApproximatelyEqual(PositionMapper.position(ladder: slept, steps: 8_000), 0.855, tolerance: 0.001))
        #expect(isApproximatelyEqual(PositionMapper.position(ladder: slept, steps: 10_000), 1.0, tolerance: 1e-12))
        #expect(isApproximatelyEqual(PositionMapper.position(ladder: SceneFixtures.shortSleepLadder, steps: 0), 0, tolerance: 1e-12))
        // 钳 [0, 1]：超封顶仍 1；非有限步数按 0 步。
        #expect(PositionMapper.position(ladder: slept, steps: 25_000) == 1)
        #expect(isApproximatelyEqual(PositionMapper.position(ladder: slept, steps: .nan), 0.234, tolerance: 0.001))
        // 合成后的 position 与阶梯层同值。
        let composed = SceneComposer.compose(SceneFixtures.inputs(stepsNow: 6_000))
        #expect(isApproximatelyEqual(composed.position, 0.630, tolerance: 0.001))
    }

    @Test("虚线投影只在 û − u > 0.05 时出现且封顶")
    func projectionGapAndCap() {
        let ladder = SceneFixtures.sleptLadder
        // 6,000 步、10 步/分、13 h 剩余 → 6,000 + 7,800 = 13,800，封顶 10,000 → û = 1.0。
        let capped = PositionMapper.projection(ladder: ladder, steps: 6_000, ratePerMinute: 10, minutesRemaining: 13 * 60)
        #expect(isApproximatelyEqual(capped, 1.0, tolerance: 1e-12))
        let composedCapped = SceneComposer.compose(SceneFixtures.inputs(stepsNow: 6_000, stepRatePerMinute120: 10, habitualBedtime: SceneFixtures.now.addingTimeInterval(13 * 60 * 60)))
        #expect(composedCapped.projectedPosition.map { isApproximatelyEqual($0, 1.0, tolerance: 1e-12) } == true)

        // 6,000 步、0.5 步/分、100 min → 6,050 步：û − u ≈ 0.006 ≤ 0.05 → 不画。
        let tiny = SceneComposer.compose(SceneFixtures.inputs(stepsNow: 6_000, stepRatePerMinute120: 0.5, habitualBedtime: SceneFixtures.now.addingTimeInterval(100 * 60)))
        #expect(tiny.projectedPosition == nil)
        // 剩余分钟为负 → 按 0 → û = u → 不画。
        let pastBedtime = SceneComposer.compose(SceneFixtures.inputs(stepsNow: 6_000, stepRatePerMinute120: 10, habitualBedtime: SceneFixtures.now.addingTimeInterval(-30 * 60)))
        #expect(pastBedtime.projectedPosition == nil)
        #expect(isApproximatelyEqual(PositionMapper.projection(ladder: ladder, steps: 6_000, ratePerMinute: 10, minutesRemaining: -30), 0.630, tolerance: 0.001))
        // 恰在阈值附近：6,000 → 7,000 步（u 0.630 → 0.742，差 0.11）画；6,000 → 6,300（u 0.664，差 0.034）不画。
        let shown = SceneComposer.compose(SceneFixtures.inputs(stepsNow: 6_000, stepRatePerMinute120: 10, habitualBedtime: SceneFixtures.now.addingTimeInterval(100 * 60)))
        #expect(shown.projectedPosition.map { isApproximatelyEqual($0, 0.742, tolerance: 0.001) } == true)
        let hidden = SceneComposer.compose(SceneFixtures.inputs(stepsNow: 6_000, stepRatePerMinute120: 3, habitualBedtime: SceneFixtures.now.addingTimeInterval(100 * 60)))
        #expect(hidden.projectedPosition == nil)
        // 非有限速率不外推（不让 NaN 推到封顶）。
        #expect(isApproximatelyEqual(PositionMapper.projection(ladder: ladder, steps: 6_000, ratePerMinute: .nan, minutesRemaining: 100), 0.630, tolerance: 0.001))
    }

    @Test("投影需要速率与剩余分钟，缺一为 nil")
    func projectionRequiresBothInputs() {
        let noRate = SceneComposer.compose(SceneFixtures.inputs(stepRatePerMinute120: nil, habitualBedtime: SceneFixtures.now.addingTimeInterval(600 * 60)))
        #expect(noRate.projectedPosition == nil)
        let noRemaining = SceneComposer.compose(SceneFixtures.inputs(stepRatePerMinute120: 10, habitualBedtime: nil))
        #expect(noRemaining.projectedPosition == nil)
        let both = SceneComposer.compose(SceneFixtures.inputs(stepRatePerMinute120: 10, habitualBedtime: SceneFixtures.now.addingTimeInterval(600 * 60)))
        #expect(both.projectedPosition != nil)
    }
}

// MARK: - 线稿态

@Suite("SceneComposer 线稿态")
struct SketchStateTests {

    struct Row: CustomTestStringConvertible, Sendable {
        let name: String
        let facts: SettlementFacts
        let stepsNow: Double?
        let weather: Weather?
        let expectedFlags: SketchFlags
        var testDescription: String { name }
    }

    static let rows: [Row] = [
        Row(name: "PENDING（未 SCORED）→ 虚线，天空照常", facts: SceneFixtures.facts(statusTier: nil, isScored: false), stepsNow: 6_000, weather: .clear, expectedFlags: [.dashedGround]),
        Row(name: "UNSCORABLE（有分但无档）→ 虚线", facts: SceneFixtures.facts(statusTier: nil), stepsNow: 6_000, weather: .clear, expectedFlags: [.dashedGround]),
        Row(name: "临时结算 → 虚线（即使带 Go 档）", facts: SceneFixtures.facts(statusTier: .go, isProvisional: true), stepsNow: 6_000, weather: .clear, expectedFlags: [.dashedGround]),
        Row(name: "TRAVEL → 虚线，位置照常", facts: SceneFixtures.facts(statusTier: .care, isTravel: true), stepsNow: 6_000, weather: .cloudy, expectedFlags: [.dashedGround]),
        Row(name: "睡眠记录缺失 → 虚线 + 天空空白", facts: SceneFixtures.facts(hasSleepRecord: false), stepsNow: 6_000, weather: .clear, expectedFlags: [.dashedGround, .emptySky]),
        // 3.10.0 (9 November 2026, Roger): the figure is in color whenever the picture has any of today's data.
        Row(name: "Low watch wear yesterday, steps today -> no flag, the position follows the steps", facts: SceneFixtures.facts(watchWornYesterday: false), stepsNow: 6_000, weather: .clear, expectedFlags: []),
        Row(name: "No steps today, sleep record in -> no flag, u = 0", facts: SceneFixtures.facts(), stepsNow: nil, weather: .clear, expectedFlags: []),
        Row(name: "Body age calibrating -> body locked level, figure in color", facts: SceneFixtures.facts(isAgeCalibrating: true, ageDisplayDelta: nil, ageLine: "校准中"), stepsNow: 6_000, weather: .clear, expectedFlags: [.lockedBody]),
        Row(name: "None of today's data (no sleep, no score, no steps) -> sketched figure at the start", facts: SceneFixtures.facts(statusTier: nil, isProvisional: true, isScored: false, hasSleepRecord: false), stepsNow: nil, weather: .clear, expectedFlags: [.dashedGround, .emptySky, .figureSketch]),
        Row(name: "无天气 → 天空空白", facts: SceneFixtures.facts(), stepsNow: 6_000, weather: nil, expectedFlags: [.emptySky]),
        Row(name: "一切正常 → 无标志", facts: SceneFixtures.facts(), stepsNow: 6_000, weather: .clear, expectedFlags: []),
    ]

    @Test("线稿态表（参数化，含叠加与「一切正常」）", arguments: rows)
    func sketchTable(row: Row) {
        let parameters = SceneComposer.compose(SceneFixtures.inputs(facts: row.facts, stepsNow: row.stepsNow, weather: row.weather))
        #expect(parameters.sketch == row.expectedFlags)
        // 虚线行：坡度与精神头取 Steady。
        if row.expectedFlags.contains(.dashedGround) && row.facts.hasSleepRecord {
            #expect(parameters.slopeTier == .steady)
            #expect(parameters.spirit == SceneConstants.Scene.SpiritByTier.steady)
        }
        // 天空：空白行天气为 nil，其余照常。
        if row.expectedFlags.contains(.emptySky) {
            #expect(parameters.weather == nil)
        } else {
            #expect(parameters.weather == row.weather)
        }
        // Position: no steps today -> u = 0 and no projection (a sketched figure always has none); otherwise the steps' position.
        #expect(!row.expectedFlags.contains(.figureSketch) || row.stepsNow == nil)
        if row.stepsNow == nil {
            #expect(parameters.position == 0)
            #expect(parameters.projectedPosition == nil)
        } else {
            #expect(isApproximatelyEqual(parameters.position, 0.630, tolerance: 0.001))
        }
        // 校准中：体型持平；否则按周更状态（夹具 Δ −3 ≠ 持平）。
        if row.expectedFlags.contains(.lockedBody) {
            #expect(parameters.body == .level)
        } else {
            #expect(parameters.body != .level)
        }
    }

    @Test("睡眠记录缺失：u 从睡眠项 0 出发（短睡阶梯也按睡够计），投影照画")
    func missingSleepRecordStartsFromRestedOrigin() {
        let parameters = SceneComposer.compose(SceneFixtures.inputs(
            facts: SceneFixtures.facts(hasSleepRecord: false), ladder: SceneFixtures.shortSleepLadder, stepsNow: 0,
            stepRatePerMinute120: 10, habitualBedtime: SceneFixtures.now.addingTimeInterval(600 * 60)
        ))
        #expect(isApproximatelyEqual(parameters.position, 0.234, tolerance: 0.001))   // 不是短睡的 0
        #expect(parameters.projectedPosition != nil)
        #expect(parameters.sketch == [.dashedGround, .emptySky])
        // 对照：有睡眠记录的短睡阶梯从 0 出发。
        let short = SceneComposer.compose(SceneFixtures.inputs(ladder: SceneFixtures.shortSleepLadder, stepsNow: 0))
        #expect(isApproximatelyEqual(short.position, 0, tolerance: 1e-12))
    }
}

// MARK: - 不透明度、姿态、其余字段

@Suite("SceneComposer 合成")
struct SceneComposerTests {

    @Test("不透明度端点与线性：hw 1.5 → 1.0、2.25 → 0.85、3 → 0.7、4 → 0.7；0 → 1.0")
    func opacity() {
        #expect(isApproximatelyEqual(SceneComposer.figureOpacity(halfWidth: 1.5), 1.0, tolerance: 1e-12))
        #expect(isApproximatelyEqual(SceneComposer.figureOpacity(halfWidth: 2.25), 0.85, tolerance: 1e-12))
        #expect(isApproximatelyEqual(SceneComposer.figureOpacity(halfWidth: 3), 0.7, tolerance: 1e-12))
        #expect(isApproximatelyEqual(SceneComposer.figureOpacity(halfWidth: 4), 0.7, tolerance: 1e-12))
        #expect(isApproximatelyEqual(SceneComposer.figureOpacity(halfWidth: 0), 1.0, tolerance: 1e-12))
        #expect(SceneComposer.figureOpacity(halfWidth: .nan) == 1.0)
        let composed = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(ageHalfWidth: 2.25)))
        #expect(isApproximatelyEqual(composed.figureOpacity, 0.85, tolerance: 1e-12))
        // 线稿态时仍算出（渲染忽略）。
        let sketch = SceneComposer.compose(SceneFixtures.inputs(
            facts: SceneFixtures.facts(isScored: false, hasSleepRecord: false, ageHalfWidth: 3.5), stepsNow: nil
        ))
        #expect(sketch.sketch.contains(.figureSketch))
        #expect(isApproximatelyEqual(sketch.figureOpacity, 0.7, tolerance: 1e-12))
    }

    @Test("姿态接线：stateDuration = now − stateSince、E(now)、有效状态档、入睡时刻与会话覆盖都传到 PostureMapper")
    func postureWiring() {
        // 静坐 20 分钟 → 坐着读书；静坐 5 分钟 → 站着看路；stateSince nil → 0 → 站着看路。
        #expect(SceneComposer.compose(SceneFixtures.inputs(activity: SceneFixtures.sedentaryActivity(sinceMinutesAgo: 20))).posture == .reading)
        #expect(SceneComposer.compose(SceneFixtures.inputs(activity: SceneFixtures.sedentaryActivity(sinceMinutesAgo: 5))).posture == .standing)
        var noSince = SceneFixtures.sedentaryActivity()
        noSince.stateSince = nil
        #expect(SceneComposer.compose(SceneFixtures.inputs(activity: noSince)).posture == .standing)
        // stateSince 在未来（时钟倒退）→ 时长钳 0 → 站着看路，不崩。
        #expect(SceneComposer.compose(SceneFixtures.inputs(activity: SceneFixtures.sedentaryActivity(sinceMinutesAgo: -30))).posture == .standing)
        // E(now) > 0.1 → 歇着。
        #expect(SceneComposer.compose(SceneFixtures.inputs(exerciseRecovery: 0.15)).posture == .resting)
        // 今晨 Recover → 歇着；同一 Recover 在 TRAVEL 日不评估 → 坐着读书（有效状态档为 nil）。
        #expect(SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(statusTier: .recover))).posture == .resting)
        #expect(SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(statusTier: .recover, isTravel: true))).posture == .reading)
        // 已过入睡 − 30 min → 歇着。
        let late = SceneComposer.compose(SceneFixtures.inputs(now: SceneFixtures.bedtime.addingTimeInterval(-10 * 60)))
        #expect(late.posture == .resting)
        // 会话覆盖优先。
        #expect(SceneComposer.compose(SceneFixtures.inputs(session: .walking)).posture == .walking)
        #expect(SceneComposer.compose(SceneFixtures.inputs(session: .exercising)).posture == .running)
        // 未知 → 站着看路；走路 → 走路。
        var unknown = ActivityRecognizerState.initial
        unknown.current = .unknown
        #expect(SceneComposer.compose(SceneFixtures.inputs(activity: unknown)).posture == .standing)
        var walking = SceneFixtures.sedentaryActivity()
        walking.current = .walking
        #expect(SceneComposer.compose(SceneFixtures.inputs(activity: walking)).posture == .walking)
    }

    @Test("其余字段：keyframePhase 0、subtitle 与 ageLine 透传不截断、sceneVersion = SceneEngine.version、体型来自周更状态")
    func passthroughFields() {
        let longSubtitle = String(repeating: "走", count: 30)
        let parameters = SceneComposer.compose(SceneFixtures.inputs(subtitle: longSubtitle))
        #expect(parameters.keyframePhase == 0)
        #expect(parameters.subtitle == longSubtitle)
        #expect(parameters.ageLine == "比实际 −3 岁 (35–39)")
        #expect(parameters.sceneVersion == SceneEngine.version)
        #expect(parameters.body == BodyShapeSmoother.shape(for: SceneFixtures.bodyState(), isCalibrating: false))
    }

    @Test("同一 SceneInputs 两次合成逐位相同且 Codable 往返")
    func deterministicAndCodable() throws {
        let inputs = SceneFixtures.inputs(
            facts: SceneFixtures.facts(statusTier: .care, ageHalfWidth: 2.1),
            stepsNow: 5_432, stepRatePerMinute120: 7.5,
            exerciseRecovery: 0.05, weather: .cloudy, session: nil, subtitle: "走 25 分钟",
            habitualBedtime: SceneFixtures.now.addingTimeInterval(400 * 60)
        )
        let first = SceneComposer.compose(inputs)
        let second = SceneComposer.compose(inputs)
        #expect(first == second)
        #expect(first.hashValue == second.hashValue)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let firstData = try encoder.encode(first)
        let secondData = try encoder.encode(second)
        #expect(firstData == secondData)   // 逐位相同
        #expect(try JSONDecoder().decode(SceneParameters.self, from: firstData) == first)

        // 输入本身也往返。
        let inputsData = try encoder.encode(inputs)
        let decodedInputs = try JSONDecoder().decode(SceneInputs.self, from: inputsData)
        #expect(decodedInputs == inputs)
        #expect(SceneComposer.compose(decodedInputs) == first)

        // 线稿态与 nil 字段的往返。
        let sketch = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(statusTier: nil, hasSleepRecord: false), stepsNow: nil, weather: nil))
        #expect(try JSONDecoder().decode(SceneParameters.self, from: encoder.encode(sketch)) == sketch)
        #expect(sketch.weather == nil && sketch.projectedPosition == nil)
        #expect(try JSONDecoder().decode(SketchFlags.self, from: encoder.encode(sketch.sketch)) == sketch.sketch)
    }
}
