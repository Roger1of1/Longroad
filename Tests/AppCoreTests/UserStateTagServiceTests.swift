import Foundation
import Ingestion
import Storage
import Synchronization
import Testing
import VitalsCore
@testable import AppCore

/// `onChange` 被调的次数。
private final class TagChangeCounter: Sendable {
    private let value = Mutex(0)
    var count: Int { value.withLock { $0 } }
    func increment() { value.withLock { $0 += 1 } }
}

/// 用户一键标「身体不适」的服务（阶段 7 Task 15，裁定 R-P7-25）：开始 / 结束 / 删除各落一条 `userStateTag` 事件，读口按事件顺序折叠；
/// 日子取注入日历的当地日零点；同一刻的几次改动按先后折叠；`onChange` 每次落库后调一次。
@Suite("UserStateTagService：落事件、折叠、日子与改动钩子", .serialized)
struct UserStateTagServiceTests {

    /// 固定时钟（同一秒里的几次改动，测记录时刻的错开）。
    private static let now = Fixture.at(day: 3, hour: 9.5)

    @Test("开始 → 进行中、开始日是当地日零点、id = state.<秒>；结束 → 结束日；删除 → 读不到；事件全留、记录时刻严格递增；onChange 每次都调")
    func beginEndRemove() async throws {
        let store = try Fixture.makeStore()
        let calls = TagChangeCounter()
        let service = UserStateTagService(
            store: store, calendar: Fixture.calendar, now: { Self.now }, onChange: { calls.increment() }
        )
        let tag = try await service.begin(kind: .feelingUnwell, on: Fixture.at(day: 2, hour: 15))
        #expect(tag.firstDay == Fixture.at(day: 2, hour: 0) && tag.lastDay == nil)
        #expect(tag.id == "state.\(Int(Self.now.timeIntervalSince1970))" && tag.source == .userTag && tag.createdAt == Self.now)
        // 同一秒再开一段：id 加序号。
        let second = try await service.begin(kind: .feelingUnwell, on: Fixture.at(day: 3, hour: 8))
        #expect(second.id == "\(tag.id).2")
        let ended = try await service.end(id: tag.id, on: Fixture.at(day: 4, hour: 22))
        #expect(ended.lastDay == Fixture.at(day: 4, hour: 0))
        #expect(await service.tags() == [ended, second])
        try await service.remove(id: second.id)
        #expect(await service.tags() == [ended])
        let events = try await store.events(kind: UserStateTagChange.eventKind)
        #expect(events.count == 4)
        let times = events.map(\.recordedAt)
        #expect(zip(times, times.dropFirst()).allSatisfy { $0 < $1 }, "同一刻的改动按先后错开，折叠有确定的顺序")
        #expect(calls.count == 4)
        // 引擎读的是同一份（加上导入 journal 推出的，这里没有）。
        #expect(try await UserStateTagSources.all(store: store, cycles: []) == [ended])
    }

    @Test("结束日早于开始按开始；没有这个 id 的结束或删除被拒且不落")
    func edgeCases() async throws {
        let store = try Fixture.makeStore()
        let service = UserStateTagService(store: store, calendar: Fixture.calendar, now: { Self.now })
        let tag = try await service.begin(kind: .feelingUnwell, on: Fixture.at(day: 5, hour: 10))
        let ended = try await service.end(id: tag.id, on: Fixture.at(day: 1, hour: 10))
        #expect(ended.lastDay == ended.firstDay)
        await #expect(throws: UserStateTagError.notFound) { try await service.end(id: "state.0", on: Self.now) }
        await #expect(throws: UserStateTagError.notFound) { try await service.remove(id: "state.0") }
        #expect(try await store.events(kind: UserStateTagChange.eventKind).count == 2)
    }
}
