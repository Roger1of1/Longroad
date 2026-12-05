import FocusSession
import Foundation
import SceneEngine
import SceneRendering
import Storage
import Synchronization
import VitalsCore
@testable import WidgetCore

/// 固定偏移 +8 h 的日历与 2026-03-01（与 AppCore / SceneEngine 测试同一天），测试不读时钟、不读本机时区。
enum Fixture {
    static let offset: TimeInterval = 8 * 3_600
    static let calendar = Calendar.deterministic(offset: offset)
    /// 2026-03-01T00:00:00+08:00。
    static let day0 = Date(timeIntervalSince1970: 1_772_294_400)

    static func at(day: Int = 0, hour: Double) -> Date {
        day0.addingTimeInterval(Double(day) * 86_400 + hour * 3_600)
    }

    /// The light's entries of an evening (D-UI-17, `SceneDaylight.moments`): the local half hours from 17:00 to 20:00, whose
    /// light differs from the half hour before (`SceneRenderingConstants.Daylight`).
    static func eveningLight(day: Int = 0) -> [Date] {
        stride(from: 17.0, through: 20.0, by: 0.5).map { at(day: day, hour: $0) }
    }

    /// The light's entries of a morning: the local half hours from 05:00 to 07:30.
    static func morningLight(day: Int) -> [Date] {
        stride(from: 5.0, through: 7.5, by: 0.5).map { at(day: day, hour: $0) }
    }

    static func minutes(_ value: Double, after origin: Date) -> Date {
        origin.addingTimeInterval(value * 60)
    }

    /// Steady 的平地（until SceneEngine 3.14.0 a gentle slope）、晴、走着、u 0.4 的一张画；年龄行文案默认「比实际 −3 岁 (35–39)」。
    static func base(ageLine: String = "比实际 −3 岁 (35–39)", subtitle: String = "", posture: Posture = .walking) -> SceneParameters {
        SceneParameters(
            slopeTier: .steady,
            position: 0.4,
            projectedPosition: nil,
            weather: .clear,
            body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady,
            posture: posture,
            keyframePhase: 0,
            sketch: [],
            figureOpacity: 1,
            subtitle: subtitle,
            ageLine: ageLine,
            sceneVersion: SceneEngine.version
        )
    }

    static func snapshot(
        base: SceneParameters = base(),
        generatedAt: Date = at(hour: 10),
        weather: [WeatherTransition] = [],
        postures: [PostureInterval] = [],
        eveningEntryAt: Date? = at(hour: 20),
        ageLineUntil: Date? = nil,
        eveningSubtitle: String? = nil
    ) -> SceneSnapshot {
        SceneSnapshot(
            base: base,
            generatedAt: generatedAt,
            weatherTimeline: weather,
            postureTimeline: postures,
            eveningEntryAt: eveningEntryAt,
            ageLineUntil: ageLineUntil,
            eveningSubtitle: eveningSubtitle
        )
    }

    /// Steady 40/5 的读书会话：从 `start` 起读 / 走交替到 3 h 兜底，走动段各 Δu 0.02。
    static func readingPostures(from start: Date) -> [PostureInterval] {
        var intervals: [PostureInterval] = []
        var cursor = start
        let end = start.addingTimeInterval(FocusConstants.readingTimeout)
        while cursor < end {
            let readEnd = min(cursor.addingTimeInterval(40 * 60), end)
            intervals.append(PostureInterval(start: cursor, end: readEnd, posture: .reading, positionDelta: 0))
            cursor = readEnd
            guard cursor < end else { break }
            let walkEnd = min(cursor.addingTimeInterval(5 * 60), end)
            intervals.append(PostureInterval(start: cursor, end: walkEnd, posture: .walking, positionDelta: 0.02))
            cursor = walkEnd
        }
        return intervals
    }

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

    /// 每个测试独占的 UserDefaults 域。
    static func makeDefaults() -> UserDefaults {
        let name = "WidgetCoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        return defaults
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

/// 字符串里有没有阿拉伯数字（规格 10.6「无数字原则」）。
func containsDigit(_ text: String) -> Bool {
    text.rangeOfCharacter(from: .decimalDigits) != nil
}
