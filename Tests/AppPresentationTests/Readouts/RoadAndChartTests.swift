import Foundation
import SceneEngine
import Testing
@testable import AppPresentation

/// What the steps' card and the pages' small drawings need: today's steps, a length of time in hours and minutes, scales and rules, the
/// steps' curve. Pure types only, so these run on Linux too (exception E10).
@Suite("Readouts: steps, durations, scales and rules, the steps' curve")
struct RoadAndChartTests {

    private static func parameters(position: Double, sketch: SketchFlags = []) -> SceneParameters {
        SceneParameters(
            slopeTier: .steady, position: position, projectedPosition: nil, weather: .clear, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .walking, keyframePhase: 0, sketch: sketch, figureOpacity: 1,
            subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    // MARK: - Today's steps

    /// The dashed line's two ends, as `StepsCurve.projection` gives them.
    private static func projection(from now: Double, to bedtime: Double) -> [StepsCurve.Point] {
        let start = Date(timeIntervalSince1970: 1_790_000_000)
        return [StepsCurve.Point(at: start, steps: now), StepsCurve.Point(at: start.addingTimeInterval(8 * 3_600), steps: bedtime)]
    }

    /// Until 25 December 2026 the reading was the place on the road in per cent, with last night's hours beside it: the person took
    /// it for a share of a goal (D-UI-25). It is the count now, and where the day's pace leads.
    @Test("Today's steps are a whole number; where the pace leads by bedtime is said to the hundred, and only while it is more")
    func stepsAndBedtime() {
        let day = RoadReadout.make(
            parameters: Self.parameters(position: 0.624), stepsNow: 6_240.4, projection: Self.projection(from: 6_240.4, to: 9_137), cap: 10_000
        )
        let reading = RoadReadout(position: 0.624, steps: 6_240, heading: 9_100, cap: 10_000)
        #expect(day == .reading(reading) && reading.byBedtime == 9_100)
        #expect(StepsCurve.estimate(9_150) == 9_200 && StepsCurve.estimate(9_149) == 9_100)

        let noPace = RoadReadout.make(parameters: Self.parameters(position: 0.07), stepsNow: 520, projection: nil, cap: nil)
        #expect(noPace == .reading(RoadReadout(position: 0.07, steps: 520, heading: nil)))
        let evening = RoadReadout.make(
            parameters: Self.parameters(position: 0.9), stepsNow: 9_120, projection: Self.projection(from: 9_120, to: 9_140), cap: 10_000
        )
        let atRest = RoadReadout(position: 0.9, steps: 9_120, heading: 9_120, cap: 10_000)
        #expect(evening == .reading(atRest), "the day's own number is never under the steps so far")
        #expect(atRest.byBedtime == nil, "\"9,120 steps, about 9,100 by bedtime\" says nothing")
    }

    /// The projection ends at the last step of the ladder the road is drawn by, so "10,000" there is "10,000 or more" (`SceneTodayDetail.stepCap`).
    @Test("Where the pace leads is not said once the projection has been cut, and the readout keeps it")
    func cutProjection() {
        func reading(to bedtime: Double, cap: Double?) -> RoadReadout? {
            let road = RoadReadout.make(
                parameters: Self.parameters(position: 0.6), stepsNow: 6_240, projection: Self.projection(from: 6_240, to: bedtime), cap: cap
            )
            guard case .reading(let reading) = road else { return nil }
            return reading
        }
        #expect(reading(to: 10_000, cap: 10_000)?.byBedtime == nil && reading(to: 10_000, cap: 10_000)?.heading == 10_000)
        #expect(reading(to: 9_960, cap: 10_000)?.byBedtime == nil, "as it would be said, it is the cut")
        #expect(reading(to: 9_940, cap: 10_000)?.byBedtime == 9_900 && reading(to: 8_000, cap: 8_000)?.byBedtime == nil)
        #expect(reading(to: 10_000, cap: nil)?.byBedtime == 10_000)
    }

    @Test("No picture, no step sample or a broken place on the road: waiting, never a card of steps without a number; zero steps are a reading")
    func stepsWaiting() {
        #expect(RoadReadout.make(parameters: nil, stepsNow: 3_000, projection: nil, cap: nil) == .waiting)
        #expect(RoadReadout.make(parameters: Self.parameters(position: 0), stepsNow: nil, projection: nil, cap: nil) == .waiting)
        #expect(RoadReadout.make(parameters: Self.parameters(position: 0.3), stepsNow: nil, projection: nil, cap: nil) == .waiting)
        #expect(RoadReadout.make(parameters: Self.parameters(position: .nan), stepsNow: 100, projection: nil, cap: nil) == .waiting)
        let zero = RoadReadout.make(parameters: Self.parameters(position: 0), stepsNow: 0, projection: nil, cap: nil)
        #expect(zero == .reading(RoadReadout(position: 0, steps: 0, heading: nil)))
        let over = RoadReadout.make(parameters: Self.parameters(position: 1.2), stepsNow: 12_000, projection: nil, cap: nil)
        #expect(over == .reading(RoadReadout(position: 1, steps: 12_000, heading: nil)))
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
