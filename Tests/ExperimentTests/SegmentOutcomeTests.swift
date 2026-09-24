import Foundation
import FocusSession
import Testing
import VitalsCore
@testable import Experiment

@Suite("段级结局：读段心率与会话自评的归属（规格 9.2 近端结局）")
struct SegmentOutcomeTests {
    /// 从起点起、5 分钟对齐的心率桶。
    private func buckets(_ values: [Double?]) -> [HeartRateBucket] {
        values.enumerated().map { HeartRateBucket(start: ExperimentFixture.at(Double($0.offset) * 5), meanHR: $0.element) }
    }

    @Test("段心率：覆盖率与抬升；会话提前结束按实际截断")
    func segmentHeartRate() throws {
        let segment = Segment(kind: .reading, start: ExperimentFixture.at(0), end: ExperimentFixture.at(25))
        // 读段 [0, 25) 的五个桶 70、—、74、78、—；窗外的桶（25 分钟起的 200 bpm）不许混进来。
        let grid = buckets([70, nil, 74, 78, nil, 200, 200])

        let full = SegmentHeartRate.outcome(segment: segment, sessionEnd: ExperimentFixture.at(60), buckets: grid, baseline: 65)
        #expect(isApproximatelyEqual(try #require(full.elevationBPM), 9, tolerance: 1e-12))    // (70 + 74 + 78) / 3 − 65
        #expect(isApproximatelyEqual(full.coverage, 0.6, tolerance: 1e-12))                     // 3 / 5

        // 会话在第 12 分钟结束：窗 [0, 12) 只剩 0、5、10 三个桶。
        let early = SegmentHeartRate.outcome(segment: segment, sessionEnd: ExperimentFixture.at(12), buckets: grid, baseline: 65)
        #expect(isApproximatelyEqual(try #require(early.elevationBPM), 7, tolerance: 1e-12))    // (70 + 74) / 2 − 65
        #expect(isApproximatelyEqual(early.coverage, 2.0 / 3.0, tolerance: 1e-12))

        // 桶顺序打乱不改结果。
        let shuffled = SegmentHeartRate.outcome(segment: segment, sessionEnd: ExperimentFixture.at(60), buckets: grid.reversed(), baseline: 65)
        #expect(shuffled.elevationBPM == full.elevationBPM && shuffled.coverage == full.coverage)

        // 窗内全无心率：抬升 nil（不是 0），覆盖 0；读段开始前会话已结束：空窗。
        let silent = SegmentHeartRate.outcome(segment: segment, sessionEnd: ExperimentFixture.at(60), buckets: buckets([nil, nil, nil, nil, nil]), baseline: 65)
        #expect(silent.elevationBPM == nil && silent.coverage == 0)
        let later = Segment(kind: .reading, start: ExperimentFixture.at(30), end: ExperimentFixture.at(55))
        let ended = SegmentHeartRate.outcome(segment: later, sessionEnd: ExperimentFixture.at(20), buckets: grid, baseline: 65)
        #expect(ended.elevationBPM == nil && ended.coverage == 0)
    }

    @Test("自评归属：结束在读段内 ≥ 10 分钟 → 该段；在走动段 → 前一读段带延迟；读段 < 10 分钟 → nil")
    func ratingAttribution() throws {
        // 25/5：读 0–25、走 25–30、读 30–55、走 55–60、……
        let rhythms = [Rhythm(readingMinutes: 25, walkingMinutes: 5)]
        func attribution(_ minutes: Double, reason: EndReason = .user) -> (index: Int, delayMinutes: Double)? {
            RatingAttribution.readingIndex(session: ExperimentFixture.endedReadingSession(rhythms: rhythms, endMinutes: minutes, reason: reason))
        }

        let inFirst = try #require(attribution(20))
        #expect(inFirst.index == 0 && inFirst.delayMinutes == 0)
        let atTen = try #require(attribution(10))                   // 恰 10 分钟：合格下限含端点
        #expect(atTen.index == 0)
        #expect(attribution(9.5) == nil)                            // 读段 0 不足 10 分钟

        let inWalk = try #require(attribution(27))                  // 走动段 0 已过 2 分钟 → 读段 0
        #expect(inWalk.index == 0)
        #expect(isApproximatelyEqual(inWalk.delayMinutes, 2, tolerance: 1e-9))

        #expect(attribution(35) == nil)                             // 读段 1 只读了 5 分钟
        let inSecond = try #require(attribution(42))
        #expect(inSecond.index == 1 && inSecond.delayMinutes == 0)
        let inSecondWalk = try #require(attribution(57.5))
        #expect(inSecondWalk.index == 1)
        #expect(isApproximatelyEqual(inSecondWalk.delayMinutes, 2.5, tolerance: 1e-9))

        // 未结束、兜底收尾（结束时刻 = 兜底，不落在任何段内）、运动会话：都不归属。
        #expect(RatingAttribution.readingIndex(session: ExperimentFixture.readingSession(rhythms: rhythms)) == nil)
        #expect(attribution(200) == nil)
        var exercise = FocusSessionMachine.start(
            kind: .exercise, at: ExperimentFixture.start, statusTier: .steady, rhythm: rhythms[0], id: ExperimentFixture.sessionID
        )
        FocusSessionMachine.end(&exercise, at: ExperimentFixture.at(30), reason: .auto)
        #expect(RatingAttribution.readingIndex(session: exercise) == nil)
    }
}
