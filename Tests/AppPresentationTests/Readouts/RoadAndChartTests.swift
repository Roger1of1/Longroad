import Foundation
import SceneEngine
import Testing
@testable import AppPresentation

/// 首页第四条与详情页小图要的几样：今天的路（D-UI-10 第 8 条）、时长拆成时分、坐标换算与格线、累计步数曲线。
/// 只用纯包的类型：也在云端的探测包里编、跑（例外 E10）。
@Suite("Readouts：今天的路、时长、坐标与格线、步数曲线")
struct RoadAndChartTests {

    private static func parameters(position: Double, sketch: SketchFlags = []) -> SceneParameters {
        SceneParameters(
            slopeTier: .steady, position: position, projectedPosition: nil, weather: .clear, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .walking, keyframePhase: 0, sketch: sketch, figureOpacity: 1,
            subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    // MARK: - 今天的路

    @Test("今天的路：u 四舍五入成百分数、步数取整；昨晚睡着的时长在写 slept、不在写 sleep not in yet；首跑写 steps only")
    func roadReadingAndContexts() {
        let slept = RoadReadout.make(parameters: Self.parameters(position: 0.624), stepsNow: 6_240.4, sleptHours: 7 + 1.0 / 3, firstRun: false)
        #expect(slept == .reading(RoadReadout(percent: 62, position: 0.624, steps: 6_240, context: .slept(hours: 7 + 1.0 / 3))))

        let waiting = RoadReadout.make(parameters: Self.parameters(position: 0.07), stepsNow: 520, sleptHours: nil, firstRun: false)
        #expect(waiting == .reading(RoadReadout(percent: 7, position: 0.07, steps: 520, context: .sleepNotIn)))

        let first = RoadReadout.make(parameters: Self.parameters(position: 0.71), stepsNow: 7_180, sleptHours: 7, firstRun: true)
        #expect(first == .reading(RoadReadout(percent: 71, position: 0.71, steps: 7_180, context: .stepsOnly)))
    }

    @Test("今天的路：没有画 → 还没有；没有步数样本、小人也停在起点 → 还没有；没有步数但小人走了 → 照出（步数写「—」）；u 钳到 0…1")
    func roadWaitingAndClamps() {
        #expect(RoadReadout.make(parameters: nil, stepsNow: 3_000, sleptHours: 7, firstRun: false) == .waiting)
        #expect(RoadReadout.make(parameters: Self.parameters(position: 0), stepsNow: nil, sleptHours: 7, firstRun: false) == .waiting)
        #expect(RoadReadout.make(parameters: Self.parameters(position: .nan), stepsNow: 100, sleptHours: 7, firstRun: false) == .waiting)
        let noSteps = RoadReadout.make(parameters: Self.parameters(position: 0.3), stepsNow: nil, sleptHours: 6, firstRun: false)
        #expect(noSteps == .reading(RoadReadout(percent: 30, position: 0.3, steps: nil, context: .slept(hours: 6))))
        let zeroSteps = RoadReadout.make(parameters: Self.parameters(position: 0), stepsNow: 0, sleptHours: 6, firstRun: false)
        #expect(zeroSteps == .reading(RoadReadout(percent: 0, position: 0, steps: 0, context: .slept(hours: 6))), "走了 0 步也是读数")
        let over = RoadReadout.make(parameters: Self.parameters(position: 1.2), stepsNow: 12_000, sleptHours: 8, firstRun: false)
        #expect(over == .reading(RoadReadout(percent: 100, position: 1, steps: 12_000, context: .slept(hours: 8))))
    }

    // MARK: - 时长

    @Test("时长：四舍五入到整分钟再拆成时、分；负数与非有限为 nil")
    func durationParts() {
        #expect(DurationParts.make(seconds: 4 * 3_600 + 10 * 60) == DurationParts(hours: 4, minutes: 10))
        #expect(DurationParts.make(seconds: 59 * 60 + 40) == DurationParts(hours: 1, minutes: 0))
        #expect(DurationParts.make(seconds: 29) == DurationParts(hours: 0, minutes: 0))
        #expect(DurationParts.make(hours: 7 + 1.0 / 3) == DurationParts(hours: 7, minutes: 20))
        #expect(DurationParts.make(hours: 5 + 50.0 / 60) == DurationParts(hours: 5, minutes: 50))
        #expect(DurationParts.make(seconds: -1) == nil)
        #expect(DurationParts.make(hours: .infinity) == nil)
    }

    @Test("倒数：不足一分钟按一分钟（不写「0 m」），其余同四舍五入；负数与非有限为 nil")
    func durationCountdown() {
        #expect(DurationParts.make(countdown: 23) == DurationParts(hours: 0, minutes: 1))
        #expect(DurationParts.make(countdown: 0) == DurationParts(hours: 0, minutes: 1))
        #expect(DurationParts.make(countdown: 89) == DurationParts(hours: 0, minutes: 1))
        #expect(DurationParts.make(countdown: 4 * 3_600 + 10 * 60) == DurationParts(hours: 4, minutes: 10))
        #expect(DurationParts.make(countdown: -1) == nil)
        #expect(DurationParts.make(countdown: .nan) == nil)
    }

    // MARK: - 坐标与格线

    @Test("线性映射：两端对上、中点居中；纵轴翻转；值域退化或非有限落在正中")
    func linearScale() {
        let x = ChartScale.Linear(domain: 34...62, range: 3...53)
        #expect(x.position(of: 34) == 3 && x.position(of: 62) == 53 && x.position(of: 48) == 28)
        let y = ChartScale.Linear(domain: 0...10, range: 0...100, flipped: true)
        #expect(y.position(of: 10) == 0 && y.position(of: 0) == 100 && y.position(of: 2.5) == 75)
        #expect(ChartScale.Linear(domain: 5...5, range: 0...10).position(of: 5) == 5)
        #expect(x.position(of: .nan) == 28)
    }

    @Test("值域：最小到最大各外扩一点；太窄时撑开；没有有限值为 nil")
    func paddedDomain() throws {
        let domain = try #require(ChartScale.paddedDomain([40, 50, .nan], padding: 0.1))
        #expect(abs(domain.lowerBound - 39) < 1e-9 && abs(domain.upperBound - 51) < 1e-9)
        #expect(ChartScale.paddedDomain([37], padding: 0, minimumSpan: 4) == 35...39)
        #expect(ChartScale.paddedDomain([.infinity]) == nil)
        #expect(ChartScale.paddedDomain([]) == nil)
    }

    @Test("格线：步长取 1、2、5 × 10ⁿ，只给严格落在值域里的；值域退化为空")
    func ticks() {
        #expect(ChartScale.ticks(in: 34...62, count: 3) == [40, 50, 60])
        #expect(ChartScale.ticks(in: 0...10_000, count: 2) == [5_000])
        #expect(ChartScale.ticks(in: 0...10_001, count: 2) == [5_000, 10_000])
        #expect(ChartScale.ticks(in: 33...42.5, count: 2) == [35, 40])
        #expect(ChartScale.ticks(in: 5...5, count: 3).isEmpty)
        #expect(ChartScale.ticks(in: 0...10, count: 0).isEmpty)
    }

    // MARK: - 步数曲线

    @Test("累计步数：从起点 0 步起，每个有步数的桶在桶末累加；没有步数的桶不加；此刻之后与起点之前的桶不算；末点是此刻")
    func cumulativeSteps() {
        let since = Date(timeIntervalSince1970: 1_791_500_000)
        let now = since.addingTimeInterval(1_000)
        let buckets = [
            ActivityBucket(start: since.addingTimeInterval(-300), steps: 999, heartRate: nil),
            ActivityBucket(start: since.addingTimeInterval(300), steps: 200, heartRate: 80),
            ActivityBucket(start: since, steps: 100, heartRate: nil),
            ActivityBucket(start: since.addingTimeInterval(600), steps: nil, heartRate: 70),
            ActivityBucket(start: since.addingTimeInterval(900), steps: 50, heartRate: nil),
            ActivityBucket(start: since.addingTimeInterval(1_200), steps: 400, heartRate: nil),
        ]
        let points = StepsCurve.cumulative(buckets: buckets, since: since, until: now)
        #expect(points.map(\.steps) == [0, 100, 300, 350])
        #expect(points.map { $0.at.timeIntervalSince(since) } == [0, 300, 600, 1_000], "跨此刻的桶封到此刻")
        #expect(StepsCurve.cumulative(buckets: buckets, since: since, until: since).count == 1)

        let quiet = StepsCurve.cumulative(buckets: [], since: since, until: now)
        #expect(quiet.map(\.steps) == [0, 0] && quiet.last?.at == now)
    }

    /// The two totals of one page (25 December 2026): the title said 6,240 and the line ended at 6,2xx, because the curve dropped the
    /// bucket that holds the waking moment and `stepsNow` counts it. The day's buckets lie on the clock's 5-minute grid, so a night
    /// that ends at 6:52 begins the day in the bucket of 6:50.
    @Test("The curve's last point is the steps so far: the bucket that holds the waking moment counts whole, one that ended before does not")
    func curveEndsAtTheStepsSoFar() throws {
        let gridStart = Date(timeIntervalSince1970: 1_791_500_100)
        let woken = gridStart.addingTimeInterval(130)
        let now = gridStart.addingTimeInterval(1_000)
        // What `SceneService.todayDetail(at:)` reads: from the grid's start before waking up to now.
        let buckets = [
            ActivityBucket(start: gridStart, steps: 42, heartRate: nil),
            ActivityBucket(start: gridStart.addingTimeInterval(300), steps: 210, heartRate: 81),
            ActivityBucket(start: gridStart.addingTimeInterval(600), steps: nil, heartRate: 70),
            ActivityBucket(start: gridStart.addingTimeInterval(900), steps: 63, heartRate: nil),
        ]
        let stepsNow = buckets.compactMap(\.steps).reduce(0, +)
        let points = StepsCurve.cumulative(buckets: buckets, since: woken, until: now)
        #expect(points.first == StepsCurve.Point(at: woken, steps: 0))
        #expect(points.last == StepsCurve.Point(at: now, steps: stepsNow), "the line ends where the title's number stands")
        #expect(points.map(\.steps) == [0, 42, 252, 315])
        #expect(zip(points, points.dropFirst()).allSatisfy { $0.at < $1.at }, "in order of time")

        let before = [ActivityBucket(start: gridStart.addingTimeInterval(-300), steps: 999, heartRate: nil)] + buckets
        #expect(StepsCurve.cumulative(buckets: before, since: woken, until: now).last?.steps == stepsNow, "it ended before the waking")
        let onTheGrid = StepsCurve.cumulative(buckets: before, since: gridStart, until: now)
        #expect(onTheGrid.last?.steps == stepsNow, "a bucket that ends exactly at the waking moment is the night's")
    }

    @Test("投影：此刻 → 睡前；缺一、非有限、睡前不晚于此刻为 nil；投影不低于此刻的步数")
    func projection() throws {
        let now = Date(timeIntervalSince1970: 1_791_540_000)
        let end = now.addingTimeInterval(13 * 3_600)
        let line = try #require(StepsCurve.projection(stepsNow: 6_240, at: now, projected: 9_100, until: end))
        #expect(line.map(\.steps) == [6_240, 9_100] && line.map(\.at) == [now, end])
        #expect(StepsCurve.projection(stepsNow: 6_240, at: now, projected: 5_000, until: end)?.last?.steps == 6_240)
        #expect(StepsCurve.projection(stepsNow: nil, at: now, projected: 9_100, until: end) == nil)
        #expect(StepsCurve.projection(stepsNow: 6_240, at: now, projected: 9_100, until: now) == nil)
        #expect(StepsCurve.projection(stepsNow: 6_240, at: now, projected: .nan, until: end) == nil)
    }
}
