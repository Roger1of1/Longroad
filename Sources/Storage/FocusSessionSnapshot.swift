import Foundation
import SwiftData

/// `FocusSessionRecord` 的值类型镜像，用于跨隔离域传递。与 `DailySettlementSnapshot`/
/// `SceneSnapshotSnapshot` 不同，这一个额外遵循 `Codable`——阶段 3 计划接口契约字面要求
/// （Task 12 `FocusSessionService`/Live Activity 一侧可能需要整份序列化传递，不是 Storage
/// 自己要用）。
public struct FocusSessionSnapshot: Sendable, Equatable, Codable {
    public var sessionID: String
    public var kind: String
    public var start: Date
    public var end: Date?
    public var endReason: String?
    public var statusTier: Int?
    public var readingMinutes: Int
    public var walkingMinutes: Int
    public var segmentsPayload: Data
    public var costPayload: Data?
    public var selfRating: Int?
    public var experimentArm: String?
    public var hrCoverage: Double

    public init(
        sessionID: String, kind: String, start: Date,
        end: Date?, endReason: String?, statusTier: Int?,
        readingMinutes: Int, walkingMinutes: Int,
        segmentsPayload: Data, costPayload: Data?,
        selfRating: Int?, experimentArm: String?, hrCoverage: Double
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

extension FocusSessionSnapshot {
    /// 从模型镜像。`internal`：只给同模块内的 `VitalsStore`/`ReadOnlyVitalsStore` 用。
    init(_ record: FocusSessionRecord) {
        self.init(
            sessionID: record.sessionID, kind: record.kind, start: record.start,
            end: record.end, endReason: record.endReason, statusTier: record.statusTier,
            readingMinutes: record.readingMinutes, walkingMinutes: record.walkingMinutes,
            segmentsPayload: record.segmentsPayload, costPayload: record.costPayload,
            selfRating: record.selfRating, experimentArm: record.experimentArm,
            hrCoverage: record.hrCoverage
        )
    }

    /// 进行中的会话：`end == nil` 且 `start` 最新的一行。两个 actor 的 `activeFocusSession()` 共用这一段读取。
    static func active(in context: ModelContext) throws -> FocusSessionSnapshot? {
        var descriptor = FetchDescriptor<FocusSessionRecord>(
            predicate: #Predicate { $0.end == nil },
            sortBy: [SortDescriptor(\.start, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        guard let model = try context.fetch(descriptor).first else { return nil }
        return FocusSessionSnapshot(model)
    }
}
