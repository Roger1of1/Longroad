import Foundation
import SceneEngine

/// 今天的路详情页「Steps today」的图（例外 E5 的 `SceneTodayDetail`：5 分钟桶、此刻的步数、按此刻步速推到睡前的步数）。纯函数，
/// 只做累加与裁剪，不另算步速与投影（投影是场景服务算好的 `projectedSteps`，与画面的虚线投影同一个数）。
public enum StepsCurve {

    /// 曲线上的一点：到 `at` 为止的累计步数。
    public struct Point: Sendable, Equatable {
        public let at: Date
        public let steps: Double

        public init(at: Date, steps: Double) {
            self.at = at
            self.steps = steps
        }
    }

    /// 桶长（秒；与场景刷新同一查询的 5 分钟格）。
    public static let bucketSeconds: TimeInterval = 300

    /// 累计曲线：从 `since`（0 步）起，每个有步数的桶在桶末（不晚于 `now`）累加；`since` 之前就结束的桶、`now` 之后起的桶不算，没有步数的
    /// 桶不加。时刻升序；末点是 `now`（到此刻为止的累计，与 `stepsNow` 同口径）。`now` 不晚于 `since` 时只有起点。
    ///
    /// The bucket that holds the waking moment counts whole (25 December 2026). The buckets lie on the day's 5-minute grid, so the
    /// first of the day begins up to five minutes before `since`, and `stepsNow` counts it (`SceneService.bucketGridStart`). The
    /// curve left it out until then, and the page's two totals differed: the title said one number, the line's end another.
    public static func cumulative(buckets: [ActivityBucket], since: Date, until now: Date) -> [Point] {
        var points = [Point(at: since, steps: 0)]
        guard now > since else { return points }
        var total: Double = 0
        let counted = buckets
            .filter { $0.start.addingTimeInterval(bucketSeconds) > since && $0.start < now }
            .sorted { $0.start < $1.start }
        for bucket in counted {
            guard let steps = bucket.steps, steps.isFinite, steps > 0 else { continue }
            total += steps
            points.append(Point(at: min(bucket.start.addingTimeInterval(bucketSeconds), now), steps: total))
        }
        if points.last?.at != now {
            points.append(Point(at: now, steps: total))
        }
        return points
    }

    /// Steps that are only estimated, as every sentence and label writes them: to the hundred ("About 9,100 by bedtime", "~9,100").
    public static func estimate(_ steps: Double) -> Int {
        Int((steps / 100).rounded()) * 100
    }

    /// 虚线投影：此刻（`now`, `stepsNow`）→ 睡前（`end`, `projected`）；任一缺失、非有限，或 `end` 不晚于此刻为 nil。
    public static func projection(stepsNow: Double?, at now: Date, projected: Double?, until end: Date?) -> [Point]? {
        guard let stepsNow, let projected, let end, stepsNow.isFinite, projected.isFinite, end > now else { return nil }
        return [Point(at: now, steps: stepsNow), Point(at: end, steps: max(projected, stepsNow))]
    }
}
