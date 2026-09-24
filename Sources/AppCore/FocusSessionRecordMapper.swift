import FocusSession
import Foundation
import Storage
import VitalsCore

/// `FocusSessionState` ↔ Storage `FocusSessionSnapshot`（规格 10.5「记录」的 13 列）。
/// 列是状态的完整投影：`segmentsPayload` = 预排段表、`costPayload` = 成本四量（`FocusSessionCodec`），
/// 其余逐字段对应；`selfRating` 列是事件 `selfRating` 的副本（事件是真相，Task 12 规则）。
///
/// 阶段 4 Task 8（FocusSession 3.2.0）：实验会话每对节奏可以不同，记录列 `readingMinutes` / `walkingMinutes` 只存第一对（`rhythm`）；
/// 每对节奏不另存列——`pairRhythms` 由段表反推，重启恢复后不变。`experimentArm` 列存实验的协议标签（不做实验为 nil）。
public enum FocusSessionRecordMapper {

    public static func snapshot(_ state: FocusSessionState) throws -> FocusSessionSnapshot {
        FocusSessionSnapshot(
            sessionID: state.id.uuidString,
            kind: state.kind.rawValue,
            start: state.start,
            end: state.end,
            endReason: state.endReason?.rawValue,
            statusTier: state.statusTier?.rawValue,
            readingMinutes: state.rhythm.readingMinutes,
            walkingMinutes: state.rhythm.walkingMinutes,
            segmentsPayload: try FocusSessionCodec.encodeSegments(state.plannedSegments),
            costPayload: try state.cost.map(FocusSessionCodec.encodeCost),
            selfRating: state.selfRating?.rawValue,
            experimentArm: state.experimentArm,
            hrCoverage: state.cost?.hrCoverage ?? 0
        )
    }

    /// 行 → 状态。id / kind / 节奏 / 段表任一解不开 → nil（旧版本或损坏的行按「没有会话」处理，调用方记日志）。
    public static func state(_ snapshot: FocusSessionSnapshot) -> FocusSessionState? {
        guard let id = UUID(uuidString: snapshot.sessionID),
              let kind = FocusKind(rawValue: snapshot.kind),
              snapshot.readingMinutes >= 1, snapshot.walkingMinutes >= 1,
              let segments = try? FocusSessionCodec.decodeSegments(snapshot.segmentsPayload) else {
            return nil
        }
        return FocusSessionState(
            id: id,
            kind: kind,
            start: snapshot.start,
            rhythm: Rhythm(readingMinutes: snapshot.readingMinutes, walkingMinutes: snapshot.walkingMinutes),
            statusTier: snapshot.statusTier.flatMap(StatusTier.init(rawValue:)),
            plannedSegments: segments,
            end: snapshot.end,
            endReason: snapshot.endReason.flatMap(EndReason.init(rawValue:)),
            selfRating: snapshot.selfRating.flatMap(SelfRating.init(rawValue:)),
            experimentArm: snapshot.experimentArm,
            cost: snapshot.costPayload.flatMap { try? FocusSessionCodec.decodeCost($0) }
        )
    }
}
