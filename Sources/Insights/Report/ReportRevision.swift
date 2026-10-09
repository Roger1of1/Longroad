import Foundation
import VitalsCore

/// 修正或引擎升版后的重算（R-P7-3）：原显示档、新档、原因——不改当天已显示的，只追加。
public struct ReportRevision: Sendable, Equatable, Codable {
    public let shownTier: StatusTier?
    public let recomputedTier: StatusTier?
    public let reason: RevisionReason
    public let at: Date

    public init(shownTier: StatusTier?, recomputedTier: StatusTier?, reason: RevisionReason, at: Date) {
        self.shownTier = shownTier
        self.recomputedTier = recomputedTier
        self.reason = reason
        self.at = at
    }
}
