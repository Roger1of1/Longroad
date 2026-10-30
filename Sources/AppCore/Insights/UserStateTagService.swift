import Foundation
import Ingestion
import os
import Storage
import VitalsCore

/// 用户一键标「身体不适」（阶段 7 Task 15，裁定 R-P7-25；计划 T15 的 AppCore 一节）。入口：场景屏底部「我的感觉」（`CheckInPort`，
/// 2026-10-08 起）调 `begin` / `end` / `remove`。
///
/// 每次改动落一条 `userStateTag` 事件（`UserStateTagChange`：开始、结束落 `upsert` 带整条标签，删除落 `remove`），当前的标签按事件顺序折叠
///（`UserStateTagLedger`，与 `EngineService` 读的是同一份）。记录时刻严格晚于库里上一条这种事件（同一秒里的两次改动也按先后折叠）。
/// 引擎下一次运行读到变化：改到已处理过的夜就从更早的检查点续跑（`EngineService` 类型注释「时钟拨动与身体不适」）。`onChange` 给了就在
/// 每次落库之后调一次（组合根经 `UserStateTagChangeRelay` 接 `TriggerHub.userStateTagsChanged`，经代际闸让引擎续跑）。
///
/// 日子是当地日零点（注入的日历，标的那一刻所在时区）；进行中的标签最多算 14 天（`UserStateTag.maximumOpenDays`，防忘关）。
/// 导入 journal 里的「生病」不经这里（`UserStateTagSources.importedJournal`，读的时候从 journal 表推出）。
/// 读口读库失败给空并记日志；落事件失败照抛（标签没记下要让入口知道）。
public actor UserStateTagService {

    private let store: VitalsStore
    /// Swapped when the device's time zone changes (`adopt(calendar:)`).
    private var calendar: Calendar
    private let now: @Sendable () -> Date
    private let onChange: (@Sendable () async -> Void)?
    private let logger = Logger(subsystem: "com.longroad.app", category: "insights")

    /// - `calendar`：app 的日历（开始日、结束日取它的当地日零点）。
    /// - `now`：标签的 `createdAt` 与事件的记录时刻；库代码不读系统时钟。
    /// - `onChange`：每次落库之后调一次；nil = 不调。
    public init(
        store: VitalsStore, calendar: Calendar, now: @escaping @Sendable () -> Date, onChange: (@Sendable () async -> Void)? = nil
    ) {
        self.store = store
        self.calendar = calendar
        self.now = now
        self.onChange = onChange
    }

    /// The device's time zone changed (30 October 2026, composition root `adoptCalendar`): tags begun or ended from now on take
    /// their local day from `calendar`. Stored tags keep the days they were given.
    public func adopt(calendar: Calendar) {
        self.calendar = calendar
    }

    // MARK: - 写

    /// 从 `day` 所在的当地日起开始一段（进行中）。id = `state.<创建时刻的秒>`，撞了加序号。
    @discardableResult
    public func begin(kind: UserStateKind, on day: Date) async throws -> UserStateTag {
        let createdAt = now()
        let existing = Set(try await UserStateTagSources.userTags(store: store).map(\.id))
        let base = "state.\(Int(createdAt.timeIntervalSince1970.rounded(.down)))"
        var id = base
        var suffix = 1
        while existing.contains(id) {
            suffix += 1
            id = "\(base).\(suffix)"
        }
        let tag = UserStateTag(
            id: id, kind: kind, firstDay: calendar.startOfDay(for: day), lastDay: nil, createdAt: createdAt, source: .userTag
        )
        try await append(UserStateTagChange(action: .upsert, tag: tag), at: createdAt)
        return tag
    }

    /// 结束在 `day` 所在的当地日（早于开始按开始）。没有这个 id → `UserStateTagError.notFound`。
    @discardableResult
    public func end(id: String, on day: Date) async throws -> UserStateTag {
        guard let tag = try await UserStateTagSources.userTags(store: store).first(where: { $0.id == id }) else {
            throw UserStateTagError.notFound
        }
        let ended = tag.ending(on: calendar.startOfDay(for: day))
        try await append(UserStateTagChange(action: .upsert, tag: ended), at: now())
        return ended
    }

    /// 删掉一段（误标）。没有这个 id → `UserStateTagError.notFound`。
    public func remove(id: String) async throws {
        guard let tag = try await UserStateTagSources.userTags(store: store).first(where: { $0.id == id }) else {
            throw UserStateTagError.notFound
        }
        try await append(UserStateTagChange(action: .remove, tag: tag), at: now())
    }

    // MARK: - 读

    /// 用户标的全部标签（不含导入 journal 推出的），按 (开始日, id) 升序；读不到为空。
    public func tags() async -> [UserStateTag] {
        do {
            return try await UserStateTagSources.userTags(store: store)
        } catch {
            logger.error("读用户标签失败：\(String(describing: error), privacy: .public)")
            return []
        }
    }

    // MARK: - 私有

    /// 落一条改动：记录时刻 = max(`at`, 上一条这种事件 + 1 毫秒)；周期号取那一刻库里最新的周期，只作归档。
    private func append(_ change: UserStateTagChange, at: Date) async throws {
        let previous = try await store.events(kind: UserStateTagChange.eventKind).last?.recordedAt
        let recordedAt = previous.map { max(at, $0.addingTimeInterval(0.001)) } ?? at
        let cycleID = try await store.latestCycle(before: recordedAt.addingTimeInterval(1))?.cycleID.rawValue ?? ""
        try await store.appendEvent(
            cycleID: cycleID, kind: UserStateTagChange.eventKind, detail: try CanonicalJSON.encode(change), at: recordedAt
        )
        await onChange?()
    }
}
