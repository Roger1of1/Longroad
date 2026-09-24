import Foundation
import FocusSession

/// 会话结束时那一次自评归到哪个读段（规格 9.2 近端主结局「下一读段结束时的自评」；规格 10.5「自评」）。
///
/// 按结束时刻落在预排段表的哪一段（左闭右开）：
/// - 落在读段 k 内且已读 ≥ 10 分钟 → (k, 0)：这一刻就是读段 k 的（提前）结束；
/// - 落在走动段 j 内 → (j 前面的读段, 走动已过的分钟)：自评在读段结束后、走动途中给出，延迟另记作协变量；
/// - 其余 → nil：读段不足 10 分钟（不合格单位，规格 9.2「未在开始 10 分钟内被用户结束」）、会话未结束、运动会话，
///   以及兜底收尾（结束时刻 = 兜底，不落在任何段内——3 小时自动收尾多半是人已离开，此后的自评说明不了哪个读段）。
public enum RatingAttribution {
    public static func readingIndex(session: FocusSessionState) -> (index: Int, delayMinutes: Double)? {
        guard session.kind == .reading, let end = session.end else { return nil }
        let segments = session.plannedSegments
        guard let position = segments.firstIndex(where: { $0.contains(end) }) else { return nil }
        let segment = segments[position]
        let readingsBefore = segments[..<position].reduce(0) { $0 + ($1.kind == .reading ? 1 : 0) }
        switch segment.kind {
        case .reading:
            let minutesRead = end.timeIntervalSince(segment.start) / 60
            guard minutesRead >= Double(ExperimentConstants.minimumEligibleReadingMinutes) else { return nil }
            return (readingsBefore, 0)
        case .walking:
            guard readingsBefore >= 1 else { return nil }
            return (readingsBefore - 1, end.timeIntervalSince(segment.start) / 60)
        case .exercising:
            return nil
        }
    }
}
