import Foundation
import Ingestion
import Insights
import SceneEngine
import Testing
import VitalsCore

/// 画面与详情同源的地基（阶段 7 Task 3，裁定 R-P7-3）：`Insights.HazeResolver` 与 `SceneComposer` 的线稿态在规格 10.6 的每一种情况上一一对应。
/// Since SceneEngine 3.10.0 (9 November 2026) the mapping also takes whether any step sample is in today (`sketch(for:stepsToday:)`).
/// 放在 AppCore 的测试里：`Insights` 不依赖 SceneEngine（计划 Task 3）。另对拍佩戴充分的心率桶门槛（`Insights` 不能依赖 Ingestion，
/// 那里写的是字面量；裁定 R-P7-56）。
@Suite("Insights 对拍：haze ↔ 线稿态、心率桶门槛")
struct InsightsHazeParityTests {

    /// 一种情况：结算事实位 + 场景输入里的两样（手表步数、HealthKit 可读），以及对应的 haze 输入。
    struct Case: Sendable {
        let name: String
        let facts: SettlementFacts
        let stepsAvailable: Bool
        let haze: HazeFacts
    }

    private static func facts(
        tier: StatusTier? = .steady, provisional: Bool = false, scored: Bool = true, sleep: Bool = true, watch: Bool = true,
        calibrating: Bool = false, travel: Bool = false
    ) -> SettlementFacts {
        SettlementFacts(
            statusTier: tier, isProvisional: provisional, isScored: scored, hasSleepRecord: sleep, watchWornYesterday: watch,
            isAgeCalibrating: calibrating, ageDisplayDelta: calibrating ? nil : -2, ageHalfWidth: 1.5, ageLine: "", isTravel: travel
        )
    }

    private static func haze(
        provisional: Bool = false, scored: Bool = true, sleep: Bool = true, travel: Bool = false, band: Bool = true, week: Bool = true,
        watch: Bool = true, apple: Bool = true, calibrating: Bool = false, stale: Bool = false
    ) -> HazeFacts {
        HazeFacts(
            isProvisional: provisional, isScored: scored, hasSleepRecord: sleep, isTravel: travel, bandEstablished: band,
            weekWindowEvaluable: week, watchWornYesterday: watch, appleDataAvailable: apple, isAgeCalibrating: calibrating, isStale: stale
        )
    }

    /// 规格 10.6 线稿态表的每一种情况（`SceneComposer` 的文档表与 `HazeResolver` 的文档表逐行）。快照过期按
    /// `SettlementFreshness.stale` 的改写（未 SCORED + 无睡眠记录）画。
    static let cases: [Case] = [
        Case(name: "一切正常", facts: facts(), stepsAvailable: true, haze: haze()),
        Case(name: "PENDING / 临时结算", facts: facts(tier: nil, provisional: true, scored: false), stepsAvailable: true,
             haze: haze(provisional: true, scored: false)),
        Case(name: "UNSCORABLE", facts: facts(tier: nil, scored: false), stepsAvailable: true, haze: haze(scored: false)),
        Case(name: "TRAVEL", facts: facts(tier: nil, travel: true), stepsAvailable: true, haze: haze(travel: true)),
        Case(name: "7 日窗太薄（状态档缺失）", facts: facts(tier: nil), stepsAvailable: true, haze: haze(week: false)),
        Case(name: "带未建立（状态档缺失）", facts: facts(tier: nil), stepsAvailable: true, haze: haze(band: false, week: false)),
        Case(name: "睡眠记录缺失", facts: facts(sleep: false), stepsAvailable: true, haze: haze(sleep: false)),
        Case(name: "昨日手表佩戴不足", facts: facts(watch: false), stepsAvailable: true, haze: haze(watch: false)),
        Case(name: "HealthKit 读不到", facts: facts(watch: false), stepsAvailable: false, haze: haze(watch: false, apple: false)),
        Case(name: "基准年龄校准中", facts: facts(calibrating: true), stepsAvailable: true, haze: haze(calibrating: true)),
        Case(name: "快照过期", facts: facts(scored: false, sleep: false), stepsAvailable: true, haze: haze(scored: false, sleep: false, stale: true)),
        // SceneEngine 3.10.0 (9 November 2026): the cases where the figure's color turns on today's data.
        Case(name: "Calibrating, Health data unreadable (sleep record in)", facts: facts(watch: false, calibrating: true),
             stepsAvailable: false, haze: haze(watch: false, apple: false, calibrating: true)),
        Case(name: "Stale, no steps yet (none of today's data)", facts: facts(scored: false, sleep: false), stepsAvailable: false,
             haze: haze(scored: false, sleep: false, stale: true)),
        Case(name: "Unscored, no sleep record, no steps (none of today's data), calibrating",
             facts: facts(tier: nil, scored: false, sleep: false, calibrating: true), stepsAvailable: false,
             haze: haze(scored: false, sleep: false, calibrating: true)),
    ]

    /// haze (+ whether any step sample is in today) → 线稿态（不含天气：天气缺失的天空空白与 haze 无关，这里天气恒给）。
    /// SceneEngine 3.10.0 (9 November 2026, Roger): the figure is sketched only with none of today's data, which the haze gives
    /// for the sleep record and the score and the steps give for the rest; the wear reasons map to nothing; calibration only locks
    /// the body.
    static func sketch(for haze: Haze, stepsToday: Bool = true) -> SketchFlags {
        var flags: SketchFlags = []
        if haze.isFull { flags.insert(.dashedGround) }
        let reasons = Set(haze.reasons)
        let noSleepRecord = reasons.contains(.noSleepRecord) || reasons.contains(.stale)
        if noSleepRecord { flags.insert([.dashedGround, .emptySky]) }
        let scored = reasons.isDisjoint(with: [.awaitingScore, .unscorable, .stale])
        if noSleepRecord && !scored && !stepsToday { flags.insert(.figureSketch) }
        if reasons.contains(.bodyAgeCalibrating) { flags.insert(.lockedBody) }
        return flags
    }

    private static func compose(_ testCase: Case) -> SketchFlags {
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        let inputs = SceneInputs(
            facts: testCase.facts,
            ladder: MicrolifeLadder(
                sleepMicrolives: 0, sleepMinimum: -0.47, stepKnots: [0, 4_000, 6_000, 8_000, 10_000],
                microliveKnots: [-0.8, -0.59, 0, 0.45, 0.75]
            ),
            stepsNow: testCase.stepsAvailable ? 6_000 : nil, stepRatePerMinute120: 10,
            activity: ActivityRecognizerState(
                current: .sedentary, candidate: nil, candidateBuckets: 0, exitGraceRemaining: 0, stateSince: now.addingTimeInterval(-1_200),
                lastExerciseEnd: nil, lastHeartRateAt: now
            ),
            exerciseRecovery: 0, weather: .clear, body: BodyShapeState(), session: nil, subtitle: "", now: now,
            habitualBedtime: now.addingTimeInterval(13 * 3_600)
        )
        return SceneComposer.compose(inputs).sketch
    }

    @Test("AppCoreTests：HazeResolver 与 SceneComposer 的 SketchFlags 在 10.6 的每一种情况上一一对应（参数化）", arguments: InsightsHazeParityTests.cases.indices)
    func hazeMatchesSceneSketch(index: Int) {
        let testCase = Self.cases[index]
        let haze = HazeResolver.haze(from: testCase.haze)
        #expect(Self.sketch(for: haze, stepsToday: testCase.stepsAvailable) == Self.compose(testCase), "\(testCase.name)：haze \(haze)")
    }

    @Test("佩戴充分的心率桶门槛：Insights 的字面量与 DataQualityAssessor.minimumHeartBuckets 相等")
    func heartBucketThresholdMatchesIngestion() {
        #expect(InsightsConstants.Coverage.minimumHeartBuckets == DataQualityAssessor.minimumHeartBuckets)
    }
}
