import Foundation
import VitalsCore
@testable import FocusSession

/// 浮点近似比较，容差显式写出（阶段 3 计划 Global Constraints「浮点断言」）。
func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
    abs(a - b) <= tolerance
}

/// 会话夹具：固定起点 2026-03-01 10:00 (+08:00)，全部时刻用「起点 + 分钟」的秒级算术，不经日历。
enum FocusFixture {
    static let start = Date(timeIntervalSince1970: 1_772_330_400)
    static let id = UUID(uuidString: "6F0C5B1E-0000-4000-8000-00000000A001") ?? UUID()

    /// 起点后 `minutes` 分钟。
    static func at(_ minutes: Double) -> Date {
        start.addingTimeInterval(minutes * 60)
    }

    /// 读书会话（默认 Go 平地 50/5）。
    static func reading(tier: StatusTier? = .go, rhythm: Rhythm? = nil) -> FocusSessionState {
        FocusSessionMachine.start(kind: .reading, at: start, statusTier: tier, rhythm: rhythm ?? Rhythm.standard(for: tier), id: id)
    }

    /// 运动会话。
    static func exercise() -> FocusSessionState {
        FocusSessionMachine.start(kind: .exercise, at: start, statusTier: .steady, rhythm: Rhythm.standard(for: .steady), id: id)
    }

    /// 35 岁男 k = 48/45 的黄金阶梯（与 SceneEngineTests `SceneFixtures.sleptLadder` 同值）。
    static let ladder = MicrolifeLadder(
        sleepMicrolives: 0,
        sleepMinimum: -0.4714666666666667,
        stepKnots: [0, 4_000, 6_000, 8_000, 10_000],
        microliveKnots: [-0.8, -0.5866666666666667, 0, 0.4533333333333333, 0.7466666666666666]
    )

    /// 从起点起、5 分钟对齐的心率桶：`hr(i)` 给第 i 桶均值（nil = 无样本）。
    static func buckets(count: Int, hr: (Int) -> Double?) -> [HeartRateBucket] {
        (0..<count).map { HeartRateBucket(start: at(Double($0) * 5), meanHR: hr($0)) }
    }

    /// 常量心率桶。
    static func constantBuckets(count: Int, hr: Double) -> [HeartRateBucket] {
        buckets(count: count) { _ in hr }
    }
}
