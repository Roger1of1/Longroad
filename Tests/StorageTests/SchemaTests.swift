import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 串行执行。SwiftData 的内存容器在并发创建/销毁时会段错误（实测并行 25 次崩 3 次，
/// 串行 25 次零崩）。这是 SwiftData 自身的问题，不是模型代码的问题。
/// 后续任务里凡是建 ModelContainer 的测试 suite 都要加 .serialized。
@Suite("SwiftData schema", .serialized)
struct SchemaTests {

    @Test("内存容器可以建起来")
    func inMemoryContainer() throws {
        let container = try VitalsSchema.container(inMemory: true)
        // V4 起 8 个实体：阶段 1/2 的 5 个 + 阶段 3 新增 SceneSnapshotRecord、FocusSessionRecord + 阶段 4 新增 ExperimentUnitRecord。
        // V5 (5.0.0) keeps the same 8.
        #expect(container.schema.entities.count == 8)
    }

    @Test("原始观测可以写入并读回")
    func rawObservationRoundTrip() throws {
        let container = try VitalsSchema.container(inMemory: true)
        let context = ModelContext(container)

        let observation = RawObservationRecord(
            kind: ObservationKind.recovery.rawValue,
            externalID: "93845",
            payload: Data(#"{"a":1}"#.utf8),
            observedAt: Date(timeIntervalSince1970: 1000),
            fetchedAt: Date(timeIntervalSince1970: 2000),
            sourceUpdatedAt: Date(timeIntervalSince1970: 1500)
        )
        context.insert(observation)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<RawObservationRecord>())
        #expect(fetched.count == 1)
        #expect(fetched[0].externalID == "93845")
        #expect(fetched[0].sourceUpdatedAt == Date(timeIntervalSince1970: 1500))
    }

    @Test("同一 externalID 可以存在多条 —— 幂等由查询层保证，不靠唯一约束")
    func noUniqueConstraint() throws {
        // 计划 Global Constraints 禁止 @Attribute(.unique)：它在 CloudKit 关闭时行为也不稳定，
        // 且会把"重放"变成"冲突"。幂等在 Task 9 用先查后写实现。
        let container = try VitalsSchema.container(inMemory: true)
        let context = ModelContext(container)
        for _ in 0..<2 {
            context.insert(RawObservationRecord(
                kind: ObservationKind.cycle.rawValue, externalID: "dup",
                payload: Data(), observedAt: .init(timeIntervalSince1970: 0),
                fetchedAt: .init(timeIntervalSince1970: 0),
                sourceUpdatedAt: .init(timeIntervalSince1970: 0)
            ))
        }
        try context.save()
        #expect(try context.fetch(FetchDescriptor<RawObservationRecord>()).count == 2)
    }

    @Test("引擎状态以 Double 数组存矩阵，带版本号")
    func engineStateRoundTrip() throws {
        let container = try VitalsSchema.container(inMemory: true)
        let context = ModelContext(container)

        let state = EngineStateRecord(
            featureKey: "lnRMSSD", engineVersion: "1.0.0",
            mean: [3.9], covariance: [0.25],
            degreesOfFreedom: 12, scale: 0.0225,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        context.insert(state)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<EngineStateRecord>())
        #expect(fetched[0].mean == [3.9])
        #expect(fetched[0].engineVersion == "1.0.0")
    }

    @Test("事件日志按时间可查")
    func eventLogQueryable() throws {
        let container = try VitalsSchema.container(inMemory: true)
        let context = ModelContext(container)

        for index in 0..<3 {
            context.insert(EventLogRecord(
                recordedAt: Date(timeIntervalSince1970: TimeInterval(index) * 100),
                cycleID: "c\(index)", kind: "settlement", detail: Data()
            ))
        }
        try context.save()

        var descriptor = FetchDescriptor<EventLogRecord>(
            sortBy: [SortDescriptor(\.recordedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        let latest = try context.fetch(descriptor)
        #expect(latest[0].cycleID == "c2")
    }

    @Test("结算记录带上下文标签与临时结算标志")
    func settlementRoundTrip() throws {
        let container = try VitalsSchema.container(inMemory: true)
        let context = ModelContext(container)

        let settlement = DailySettlement(
            cycleID: "93845", sleepID: "s1",
            sourceUpdatedAt: Date(timeIntervalSince1970: 100),
            settledAt: Date(timeIntervalSince1970: 200),
            microlives: 1.5, microlivesLower: 0.5, microlivesUpper: 2.5,
            baselineAgeLower: 35, baselineAgeUpper: 39,
            statusTier: 2, contextLabels: ["TRAVEL", "WEEKEND"],
            headline: "比实际 −3 岁", advice: "今天走 25 分钟",
            dataQuality: DataQuality.partial.rawValue, isProvisional: true
        )
        context.insert(settlement)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<DailySettlement>())
        #expect(fetched[0].contextLabels.contains("TRAVEL"))
        #expect(fetched[0].isProvisional)
        #expect(fetched[0].dataQuality == "partial")
    }

    @Test("模型的所有属性都有默认值，空初始化不崩")
    func modelsHaveDefaults() throws {
        // CLAUDE.md：@Model 属性必须有默认值或为 optional，否则 SwiftData 迁移会炸
        let container = try VitalsSchema.container(inMemory: true)
        let context = ModelContext(container)
        context.insert(RawObservationRecord())
        context.insert(EngineStateRecord())
        context.insert(EventLogRecord())
        context.insert(DailySettlement())
        context.insert(JournalTag())
        context.insert(SceneSnapshotRecord())
        context.insert(FocusSessionRecord())
        context.insert(ExperimentUnitRecord())
        try context.save()
        #expect(try context.fetch(FetchDescriptor<DailySettlement>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<SceneSnapshotRecord>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<FocusSessionRecord>()).count == 1)
    }

    @Test("配置为 App Group 且关闭 CloudKit")
    func configurationIsLocalOnly() throws {
        // App Store 5.1.3(ii) 禁止个人健康信息进 iCloud
        //
        // 简报原文是 `configuration.cloudKitDatabase == .none`，但当前 SDK 里
        // `ModelConfiguration.CloudKitDatabase` 只是一个只遵循 Sendable 的
        // struct（内部用三个私有字段区分 automatic/none/private），并不遵循
        // Equatable，`==` 编译不过。改用 String(describing:) 比较其调试描述，
        // 三种取值的描述互不相同（验证见下方独立脚本输出），断言意图不变：
        // 确认这里选中的是 .none 分支。
        let configuration = try VitalsSchema.configuration(inMemory: true)
        #expect(
            String(describing: configuration.cloudKitDatabase)
                == String(describing: ModelConfiguration.CloudKitDatabase.none)
        )
    }
}
