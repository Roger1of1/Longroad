import Foundation
import Testing
@testable import Ingestion

@Suite("引擎种子：一次生成、永久不变")
struct EngineSeedTests {

    /// 每个测试一份独立的 UserDefaults 域，结束时清掉，不污染别的测试与本机默认域。
    private func withIsolatedDefaults<T>(_ body: (UserDefaults) throws -> T) throws -> T {
        let suiteName = "EngineSeedTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        return try body(defaults)
    }

    @Test("seed 首次生成后再次读取原样返回")
    func generatesOnceThenReturnsStoredValue() throws {
        try withIsolatedDefaults { defaults in
            var calls = 0
            let first = EngineSeed.loadOrCreate(defaults: defaults) {
                calls += 1
                return 0x1234_5678_9ABC_DEF0
            }
            let second = EngineSeed.loadOrCreate(defaults: defaults) {
                calls += 1
                return 0xFFFF
            }
            #expect(first == 0x1234_5678_9ABC_DEF0)
            #expect(second == first)
            #expect(calls == 1)
        }
    }

    @Test("seed 以十进制字符串存储且 UInt64.max 往返无损")
    func storesDecimalStringAndRoundTripsMax() throws {
        try withIsolatedDefaults { defaults in
            let created = EngineSeed.loadOrCreate(defaults: defaults) { UInt64.max }
            #expect(created == UInt64.max)
            // 存的是字符串：`UserDefaults.set(_: Int)` 走 Int64，UInt64.max 会溢出成 −1。
            #expect(defaults.string(forKey: EngineSeed.defaultsKey) == "18446744073709551615")
            #expect(EngineSeed.loadOrCreate(defaults: defaults) { 0 } == UInt64.max)
        }
    }

    @Test("已存的值损坏时重新生成并覆盖")
    func regeneratesWhenStoredValueIsCorrupt() throws {
        try withIsolatedDefaults { defaults in
            defaults.set("not-a-number", forKey: EngineSeed.defaultsKey)
            let value = EngineSeed.loadOrCreate(defaults: defaults) { 42 }
            #expect(value == 42)
            #expect(defaults.string(forKey: EngineSeed.defaultsKey) == "42")
        }
    }
}
