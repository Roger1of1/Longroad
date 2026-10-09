import AppCore
import FocusSession
import Foundation

/// 场景屏会话面板此刻画什么（阶段 6 第 3.3 节，Task 10；规格 10.5）：段名与计时区间（`SessionProgress`）、计时的三档定性读法
///（`ProgressBucket`，裁定 R-P6-4：旁白不读百分比）、走动段的分段自评条对着哪个读段（裁定 R-P6-11）。纯函数。
///
/// 分段自评只在**读书会话的走动段**出现，对象是刚结束的读段：走动段 k 的起点 = 读段 k 的终点，经 `SegmentRatingTarget.readingIndex`
/// 解析（与 Live Activity、走动通知同一个解析，读段号与 `ExperimentUnit.readingIndex` 同源）。读段中、运动会话、收尾后都没有。
/// 设置里关掉自评、这一条已在 app 里点过的，由场景屏模型收起（`withoutSegmentRating`），不在这里判。
public struct FocusPanelState: Sendable, Equatable {
    public let progress: SessionProgress
    public let bucket: ProgressBucket
    public let segmentRating: SegmentRatingPrompt?

    public init(progress: SessionProgress, bucket: ProgressBucket, segmentRating: SegmentRatingPrompt?) {
        self.progress = progress
        self.bucket = bucket
        self.segmentRating = segmentRating
    }

    /// 会话在 `date` 的面板；已结束（含已过兜底而未落库）为 nil。
    public static func make(session: FocusSessionState, at date: Date) -> FocusPanelState? {
        guard let progress = SessionProgress.current(of: session, at: date) else { return nil }
        return FocusPanelState(
            progress: progress,
            bucket: ProgressBucket.bucket(fraction: Self.fraction(of: progress.interval, at: date)),
            segmentRating: Self.segmentRating(session: session, at: date)
        )
    }

    /// 同一面板去掉分段自评条（设置里关掉了自评，或这一条已经点过）。
    public var withoutSegmentRating: FocusPanelState {
        FocusPanelState(progress: progress, bucket: bucket, segmentRating: nil)
    }

    /// 这一段走过的比例（读段倒计时也按走过的算：「刚开始 / 过半 / 快结束」说的是这一段过了多少）。零长的段按走完。
    static func fraction(of interval: ClosedRange<Date>, at date: Date) -> Double {
        let span = interval.upperBound.timeIntervalSince(interval.lowerBound)
        guard span > 0 else { return 1 }
        return date.timeIntervalSince(interval.lowerBound) / span
    }

    /// 读书会话的走动段 → 刚结束的读段；其余 nil。
    static func segmentRating(session: FocusSessionState, at date: Date) -> SegmentRatingPrompt? {
        guard session.kind == .reading, case .walking(let walk, _) = FocusSessionMachine.phase(of: session, at: date),
              let readingIndex = SegmentRatingTarget.readingIndex(in: session, readingEnd: walk.start) else { return nil }
        return SegmentRatingPrompt(sessionID: session.id, readingIndex: readingIndex)
    }
}
