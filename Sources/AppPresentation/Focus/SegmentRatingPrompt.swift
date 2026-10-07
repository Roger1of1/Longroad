import Foundation

/// 走动段的分段自评条此刻对着哪一个读段（阶段 6 裁定 R-P6-11）：会话号与读段序号（0 起、只数读段，与 `ExperimentUnit.readingIndex`
/// 同源，经 `SegmentRatingTarget` 解析）。视图在画自评条的那一刻拿到它，点按时原样交回模型——写到哪个读段由「看到的那一条」定，
/// 不在点按时重算（走动段刚好结束时也不会落到下一段）。
public struct SegmentRatingPrompt: Sendable, Equatable, Hashable {
    public let sessionID: UUID
    public let readingIndex: Int

    public init(sessionID: UUID, readingIndex: Int) {
        self.sessionID = sessionID
        self.readingIndex = readingIndex
    }
}
