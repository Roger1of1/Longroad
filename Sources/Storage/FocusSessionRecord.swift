import Foundation
import SwiftData

/// 第四层（阶段 3）：一次专注会话的记录（规格 10.5「记录」）。
/// Added in schema 3.0.0; a plain top-level `@Model` class.
///
/// Storage 不 import `FocusSession` 包：`kind`/`endReason` 原样存 `FocusKind`/`EndReason`
/// 的 rawValue 字符串（不校验取值，读出来解不出已知枚举是调用方的事，与 `RawObservation.kind`
/// 同款处理）；`statusTier` 存 `VitalsCore.StatusTier` 的 rawValue（`Int?`，`nil` = 开始时
/// 状态档缺失）；`segmentsPayload`/`costPayload` 是不透明 JSON。
@Model
public final class FocusSessionRecord {
    /// 会话的稳定标识（`FocusSessionState.id`，`UUID` 转 `uuidString`）。
    /// `VitalsStore.upsertFocusSession` 按它先查后写，一场会话只有一行。
    public var sessionID: String = ""
    /// `FocusKind` 的 rawValue（"reading" / "exercise"）。
    public var kind: String = ""
    public var start: Date = Date(timeIntervalSince1970: 0)
    /// 结束时刻；`nil` = 进行中。`VitalsStore.activeFocusSession()` 按它是否为 `nil` 判定。
    public var end: Date?
    /// `EndReason` 的 rawValue（"user" / "auto" / "timeout"）；结束前为 `nil`。
    public var endReason: String?
    /// 开始时的今晨四档状态（`VitalsCore.StatusTier` 的 rawValue）；`nil` = 状态档缺失。
    public var statusTier: Int?
    /// 开始时按坡度选定的节奏表（`Rhythm.readingMinutes`）；两种会话都记，运动会话不用。
    public var readingMinutes: Int = 0
    /// 同上（`Rhythm.walkingMinutes`）。
    public var walkingMinutes: Int = 0
    /// `[FocusSession.Segment]` 的 JSON：会话开始时一次排好的**预排段表** `plannedSegments`（不是已发生的段；
    /// 已发生的段由 `FocusSessionMachine.completedSegments(_:until:)` 按 `end` 截断得到，不另存）。
    /// 编解码只经 `FocusSession.FocusSessionCodec`（`.sortedKeys` + 日期 `.secondsSince1970`），不用默认 `JSONDecoder()`。
    public var segmentsPayload: Data = Data()
    /// `FocusCost` 的 JSON；结束前为 `nil`，成本算好后一次性填入。编解码同上，只经 `FocusSessionCodec`。
    public var costPayload: Data?
    /// `SelfRating.rawValue`（1…5）；缺席（用户没评）为 `nil`。
    public var selfRating: Int?
    /// 规格 9.2 实验臂（阶段 4 起填；阶段 3 写的行为 `nil`）。
    public var experimentArm: String?
    /// `FocusCost.hrCoverage` 的副本，方便不解 `costPayload` 就能判断"够不够说心率"。
    public var hrCoverage: Double = 0

    public init(
        sessionID: String = "",
        kind: String = "",
        start: Date = Date(timeIntervalSince1970: 0),
        end: Date? = nil,
        endReason: String? = nil,
        statusTier: Int? = nil,
        readingMinutes: Int = 0,
        walkingMinutes: Int = 0,
        segmentsPayload: Data = Data(),
        costPayload: Data? = nil,
        selfRating: Int? = nil,
        experimentArm: String? = nil,
        hrCoverage: Double = 0
    ) {
        self.sessionID = sessionID
        self.kind = kind
        self.start = start
        self.end = end
        self.endReason = endReason
        self.statusTier = statusTier
        self.readingMinutes = readingMinutes
        self.walkingMinutes = walkingMinutes
        self.segmentsPayload = segmentsPayload
        self.costPayload = costPayload
        self.selfRating = selfRating
        self.experimentArm = experimentArm
        self.hrCoverage = hrCoverage
    }
}
