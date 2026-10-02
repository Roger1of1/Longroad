import Foundation
import Testing
import VitalsCore
@testable import HealthKitSource

/// 阶段 7 Task 34（裁定 R-P7-I4）：生殖健康三类的读取——样本映射成区间（进行中、重叠、去重、认不出的避孕方式）、`HealthKitSource` 把区间原样
/// 传给查询层、不需要来源缓存、读失败照抛（组合根与 `EngineService` 沿用上次的模型）。
@Suite("生殖健康读取（计划 Task 34）")
struct ReproductiveStatusReadTests {

    private func day(_ offset: Double) -> Date {
        Date(timeIntervalSince1970: offset * 86_400)
    }

    private func sample(_ category: HealthCategory, _ start: Double, _ end: Double, value: Int = 0) -> ReproductiveStatusSample {
        ReproductiveStatusSample(category: category, start: day(start), end: day(end), value: value)
    }

    @Test("避孕方式按原始值映射；认不出的值按「没写方式」（安全方向）；妊娠与哺乳不看值")
    func contraceptiveKinds() {
        #expect(ContraceptiveValue.kind(rawValue: ContraceptiveValue.oral) == .contraceptionOral)
        #expect(ContraceptiveValue.kind(rawValue: ContraceptiveValue.patch) == .contraceptionPatch)
        #expect(ContraceptiveValue.kind(rawValue: ContraceptiveValue.intravaginalRing) == .contraceptionRing)
        #expect(ContraceptiveValue.kind(rawValue: ContraceptiveValue.implant) == .contraceptionImplant)
        #expect(ContraceptiveValue.kind(rawValue: ContraceptiveValue.injection) == .contraceptionInjection)
        #expect(ContraceptiveValue.kind(rawValue: ContraceptiveValue.intrauterineDevice) == .contraceptionIntrauterine)
        #expect(ContraceptiveValue.kind(rawValue: ContraceptiveValue.unspecified) == .contraceptionUnspecified)
        #expect(ContraceptiveValue.kind(rawValue: 99) == .contraceptionUnspecified)
        let intervals = HealthKitSource.reproductiveIntervals(
            samples: [sample(.pregnancy, 10, 20, value: 7), sample(.lactation, 20, 30, value: 3)], upTo: day(100)
        )
        let kinds = intervals.map { $0.kind }
        #expect(kinds == [.pregnancy, .lactation])
    }

    @Test("区间：结束不早于上界、或零长的算进行中；已结束的照原样；重叠的都留、同一段只留一条；睡眠样本丢掉；按开始、种类、结束排序")
    func intervalParsing() {
        let samples = [
            sample(.lactation, 50, 80),                                         // 已结束
            sample(.contraceptive, 5, 200, value: ContraceptiveValue.oral),     // 结束在上界之后 → 进行中
            sample(.pregnancy, 40, 40),                                         // 零长 → 进行中
            sample(.contraceptive, 5, 30, value: ContraceptiveValue.intrauterineDevice),
            sample(.contraceptive, 5, 30, value: ContraceptiveValue.intrauterineDevice),  // 重复
            sample(.contraceptive, 60, 100, value: ContraceptiveValue.patch),  // 结束恰在上界 → 进行中
            sample(.sleepAnalysis, 1, 2, value: 1),
        ]
        let intervals = HealthKitSource.reproductiveIntervals(samples: samples, upTo: day(100))
        #expect(intervals == [
            ReproductiveStatusInterval(kind: .contraceptionIntrauterine, start: day(5), end: day(30)),
            ReproductiveStatusInterval(kind: .contraceptionOral, start: day(5), end: nil),
            ReproductiveStatusInterval(kind: .pregnancy, start: day(40), end: nil),
            ReproductiveStatusInterval(kind: .lactation, start: day(50), end: day(80)),
            ReproductiveStatusInterval(kind: .contraceptionPatch, start: day(60), end: nil),
        ])
        #expect(HealthKitSource.reproductiveIntervals(samples: [], upTo: day(100)).isEmpty)
    }

    @Test("同开始、同种类的两段按结束排（进行中的在后），与输入顺序无关")
    func deterministicOrder() {
        let open = sample(.pregnancy, 10, 500)
        let closed = sample(.pregnancy, 10, 20)
        let forward = HealthKitSource.reproductiveIntervals(samples: [open, closed], upTo: day(100))
        let backward = HealthKitSource.reproductiveIntervals(samples: [closed, open], upTo: day(100))
        #expect(forward == backward)
        let ends = forward.map { $0.end }
        #expect(ends == [day(20), nil])
    }

    @Test("reproductiveStatus 把区间原样传给查询层、不需要来源缓存，返回映射后的区间；查询失败照抛")
    func sourceForwardsRange() async throws {
        let fake = FakeHealthQuerying(availableSources: [])
        await fake.setReproductiveSamples([sample(.pregnancy, 10, 300), sample(.lactation, 300, 350)])
        let source = HealthKitSource(querying: fake)   // 不调 refreshSourceCache()

        let intervals = try await source.reproductiveStatus(from: .distantPast, to: day(400))
        #expect(intervals == [
            ReproductiveStatusInterval(kind: .pregnancy, start: day(10), end: day(300)),
            ReproductiveStatusInterval(kind: .lactation, start: day(300), end: day(350)),
        ])
        #expect(await fake.lastReproductiveRange == Date.distantPast..<day(400))

        await fake.setReproductiveSamples([], error: FakeQueryFailure(message: "locked"))
        await #expect(throws: FakeQueryFailure.self) {
            _ = try await source.reproductiveStatus(from: .distantPast, to: day(400))
        }
    }

    @Test("没实现生殖健康查询的替身（车道 I 之前的）缺省为空")
    func defaultIsEmpty() async throws {
        let querying = MinimalQuerying()
        #expect(try await querying.reproductiveStatusSamples(from: day(0), to: day(1)).isEmpty)
    }
}

/// 只实现协议必需方法的替身：生殖健康样本走协议扩展的缺省。
private struct MinimalQuerying: HealthQuerying {
    func sources(forQuantity quantity: HealthQuantity) async throws -> [SourceDescriptor] { [] }
    func sum(quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> Double? { nil }
    func latestSample(quantity: HealthQuantity, on day: Date, allowedSources: [SourceDescriptor]) async throws -> Double? { nil }
    func workouts(from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> [WorkoutRecord] { [] }
    func average(quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> Double? { nil }
    func latestSampleEnd(category: HealthCategory, allowedSources: [SourceDescriptor]) async throws -> Date? { nil }
    func samples(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [(date: Date, value: Double)] { [] }
    func bucketStatistics(
        quantity: HealthQuantity, from: Date, to: Date, bucketLength: TimeInterval, allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double] { [:] }
    func menstrualFlowDays(from: Date, to: Date) async throws -> [Date] { [] }
}

#if canImport(HealthKit)
import HealthKit

@Suite("生殖健康读取：HealthKit 的值与类型（计划 Task 34）")
struct ReproductiveStatusHealthKitMappingTests {

    @Test("写死的避孕原始值与 HKCategoryValueContraceptive 一致")
    func contraceptiveRawValues() {
        #expect(ContraceptiveValue.unspecified == HKCategoryValueContraceptive.unspecified.rawValue)
        #expect(ContraceptiveValue.implant == HKCategoryValueContraceptive.implant.rawValue)
        #expect(ContraceptiveValue.injection == HKCategoryValueContraceptive.injection.rawValue)
        #expect(ContraceptiveValue.intrauterineDevice == HKCategoryValueContraceptive.intrauterineDevice.rawValue)
        #expect(ContraceptiveValue.intravaginalRing == HKCategoryValueContraceptive.intravaginalRing.rawValue)
        #expect(ContraceptiveValue.oral == HKCategoryValueContraceptive.oral.rawValue)
        #expect(ContraceptiveValue.patch == HKCategoryValueContraceptive.patch.rawValue)
    }

    @Test("三个读项与查询层映射到同一个 HealthKit 类别类型")
    func objectTypes() {
        let expected: [HKObjectType] = [HKCategoryType(.contraceptive), HKCategoryType(.pregnancy), HKCategoryType(.lactation)]
        let items: [HKObjectType] = [HealthReadItem.contraceptive, .pregnancy, .lactation].map { $0.objectType }
        let queried: [HKObjectType] = [HealthCategory.contraceptive, .pregnancy, .lactation].map { HealthKitQuerying.categoryType($0) }
        #expect(items == expected)
        #expect(queried == expected)
        let added = HealthReadItem.objectTypes(for: .female).subtracting(HealthReadItem.objectTypes(for: nil))
        #expect(added == Set(expected))
    }
}
#endif
