import FocusSession
import Foundation
import SceneEngine
import Storage
import Synchronization
@testable import WidgetCore

/// The fixtures that are rows of the store (`TestSupport.swift` holds the rest).
extension Fixture {
    static func row(_ snapshot: SceneSnapshot) throws -> SceneSnapshotSnapshot {
        SceneSnapshotSnapshot(
            cycleID: "cycle-0", generatedAt: snapshot.generatedAt, reason: "settlement",
            payload: try SceneSnapshotCodec.encode(snapshot)
        )
    }

    static func focusRow(kind: FocusKind = .reading, start: Date, end: Date? = nil) -> FocusSessionSnapshot {
        FocusSessionSnapshot(
            sessionID: UUID().uuidString, kind: kind.rawValue, start: start, end: end, endReason: nil, statusTier: nil,
            readingMinutes: 40, walkingMinutes: 5, segmentsPayload: Data("[]".utf8), costPayload: nil,
            selfRating: nil, experimentArm: nil, hrCoverage: 0
        )
    }
}

/// 计数器（`open` 被调了几次）。
final class Counter: Sendable {
    private let value = Mutex(0)

    var count: Int { value.withLock { $0 } }

    func increment() {
        value.withLock { $0 += 1 }
    }
}

/// 假的只读库：原样返回或抛错。
struct FakeSource: SceneWidgetSource {
    var snapshotRow: Result<SceneSnapshotSnapshot?, any Error> = .success(nil)
    var focusRow: Result<FocusSessionSnapshot?, any Error> = .success(nil)

    func latestSceneSnapshot() async throws -> SceneSnapshotSnapshot? {
        try snapshotRow.get()
    }

    func activeFocusSession() async throws -> FocusSessionSnapshot? {
        try focusRow.get()
    }
}

struct TestError: Error, Equatable {}
