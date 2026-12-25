import AppCore
import FocusSession
import Foundation

/// 场景屏会话面板此刻画什么（阶段 6 第 3.3 节，Task 10；规格 10.5）：段名与计时区间（`SessionProgress`）、计时的三档定性读法
///（`ProgressBucket`，裁定 R-P6-4：旁白不读百分比）、走动段的分段自评条对着哪个读段（裁定 R-P6-11）。纯函数。
///
/// 分段自评只在**读书会话的走动段**出现，对象是刚结束的读段：走动段 k 的起点 = 读段 k 的终点，经 `SegmentRatingTarget.readingIndex`
/// 解析（与 Live Activity、走动通知同一个解析，读段号与 `ExperimentUnit.readingIndex` 同源）。读段中、运动会话、收尾后都没有。
/// 设置里关掉自评、这一条已在 app 里点过的，由场景屏模型收起（`withoutSegmentRating`），不在这里判。
///
/// Field Notebook 的会话条目（D-UI-10 第 23 条）另要读段之后走几分钟（`nextWalkMinutes`，纯函数 `NextWalk`）：「· then walk 5 min」是计划、
/// 不是计时，可以出数字；计时本身只画形状、只说三档词（A2）。
public struct FocusPanelState: Sendable, Equatable {
    public let progress: SessionProgress
    public let bucket: ProgressBucket
    public let segmentRating: SegmentRatingPrompt?
    /// 读段里：紧接着的走动段走几分钟（`NextWalk.minutes`）；走动段、运动、读段后面没有走动段为 nil。
    public let nextWalkMinutes: Int?
    /// On a walk: a focused stretch follows it (`NextWalk.returnsToFocus`). False off a walk, and on the last one before the limit.
    public let returnsToFocus: Bool
    /// The stretches after the first are drawn for the personal comparison in this session (`FocusSessionState.experimentArm`). False
    /// where one rhythm holds all along: the comparison off, a short-term alert, the person's own times.
    public let lengthsChange: Bool

    public init(
        progress: SessionProgress, bucket: ProgressBucket, segmentRating: SegmentRatingPrompt?, nextWalkMinutes: Int? = nil,
        returnsToFocus: Bool = false, lengthsChange: Bool = false
    ) {
        self.progress = progress
        self.bucket = bucket
        self.segmentRating = segmentRating
        self.nextWalkMinutes = nextWalkMinutes
        self.returnsToFocus = returnsToFocus
        self.lengthsChange = lengthsChange
    }

    /// 会话在 `date` 的面板；已结束（含已过兜底而未落库）为 nil。
    public static func make(session: FocusSessionState, at date: Date) -> FocusPanelState? {
        guard let progress = SessionProgress.current(of: session, at: date) else { return nil }
        return FocusPanelState(
            progress: progress,
            bucket: ProgressBucket.bucket(fraction: Self.fraction(of: progress.interval, at: date)),
            segmentRating: Self.segmentRating(session: session, at: date),
            nextWalkMinutes: NextWalk.minutes(in: session, at: date),
            returnsToFocus: NextWalk.returnsToFocus(in: session, at: date),
            lengthsChange: session.experimentArm != nil
        )
    }

    /// The moments at which the panel of `session` can change other than by its timer and progress word (`bucket`): each planned
    /// stretch's start and end, the session's timeout and its end. Between two of them `make(session:at:)` gives the same stage,
    /// interval, walk-break rating and what comes next. Home reads its text on them (`HomeTextSchedule`), and ticks only the timer shape
    /// and the progress word every second (UI review U5, 8 November 2026). Ascending, each moment once.
    public static func boundaries(of session: FocusSessionState) -> [Date] {
        var moments: Set<Date> = [session.timeoutDate]
        for segment in session.plannedSegments {
            moments.insert(segment.start)
            moments.insert(segment.end)
        }
        if let end = session.end {
            moments.insert(end)
        }
        return moments.sorted()
    }

    /// 同一面板去掉分段自评条（设置里关掉了自评，或这一条已经点过）。
    public var withoutSegmentRating: FocusPanelState {
        FocusPanelState(
            progress: progress, bucket: bucket, segmentRating: nil, nextWalkMinutes: nextWalkMinutes, returnsToFocus: returnsToFocus,
            lengthsChange: lengthsChange
        )
    }

    /// 这一段走过的比例（读段倒计时也按走过的算：「刚开始 / 过半 / 快结束」说的是这一段过了多少）。零长的段按走完。
    /// 会话条目的计时形状（读段的一页横线、走动段的路、运动的小径）按它画，所以公开。
    public static func fraction(of interval: ClosedRange<Date>, at date: Date) -> Double {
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
