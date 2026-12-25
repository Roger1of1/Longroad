import FocusSession
import Foundation
import Storage

extension SceneWidgetFocus {

    /// 行 → 会话；已结束或种类解不开的行给 nil（按没有会话处理）。段表解不开不影响按钮，只让姿态按种类。
    /// In a file of its own (25 December 2026): the rest of the type, and the planner that uses it, need no store, so they build and
    /// are tested on Linux too (`tools/linux-check/Package.swift.linux`).
    public init?(_ row: FocusSessionSnapshot) {
        guard row.end == nil, let kind = FocusKind(rawValue: row.kind) else { return nil }
        self.init(kind: kind, start: row.start, segments: (try? FocusSessionCodec.decodeSegments(row.segmentsPayload)) ?? [])
    }
}
