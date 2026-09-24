import Foundation
import Synchronization
import WhoopClient
@testable import Ingestion

/// 阶段 5 C 线 WHOOP 限流测试共用的夹具：可拨的时钟、内存里的闸状态、记下等待的 sleeper、按顺序回放响应的假 transport。
enum WhoopTrafficFixtures {

    /// 可拨的时钟。
    final class Clock: Sendable {
        private let value: Mutex<Date>
        init(_ start: Date) { value = Mutex(start) }
        var now: Date { value.withLock { $0 } }
        func advance(_ seconds: TimeInterval) { value.withLock { $0 = $0.addingTimeInterval(seconds) } }
        func set(_ date: Date) { value.withLock { $0 = date } }
    }

    /// 内存里的闸状态（`WhoopTrafficStoring`）。
    final class MemoryStore: WhoopTrafficStoring {
        private let stored = Mutex<WhoopTrafficState?>(nil)
        func load() -> WhoopTrafficState? { stored.withLock { $0 } }
        func save(_ state: WhoopTrafficState) { stored.withLock { $0 = state } }
    }

    /// 记下每次原地重试的等待，不真睡。
    final class Sleeper: Sendable {
        private let delays = Mutex<[TimeInterval]>([])
        var recorded: [TimeInterval] { delays.withLock { $0 } }
        func sleep(_ seconds: TimeInterval) { delays.withLock { $0.append(seconds) } }
    }

    /// 按顺序回放的响应（状态码 + 头）；取完了按最后一条的规则回 `fallback`。只回空页（`/v2/cycle` 一页 0 条）。
    actor Transport: APITransport {
        private var script: [(Int, [String: String])]
        private let fallback: (Int, [String: String])
        private(set) var requests = 0

        init(_ script: [(Int, [String: String])], then fallback: (Int, [String: String]) = (200, [:])) {
            self.script = script
            self.fallback = fallback
        }

        func append(_ more: [(Int, [String: String])]) { script += more }

        func get(url: URL, bearer: String) async throws -> (Data, HTTPURLResponse) {
            requests += 1
            let (status, headers) = script.isEmpty ? fallback : script.removeFirst()
            guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers) else {
                throw WhoopError.http(status: -1)
            }
            return (Data(#"{"records":[],"next_token":null}"#.utf8), response)
        }
    }

    /// 内存里的当地日请求计数（`WhoopRequestBudgetStoring`）。
    final class BudgetStore: WhoopRequestBudgetStoring {
        private let stored = Mutex<WhoopRequestBudget?>(nil)
        init(_ budget: WhoopRequestBudget? = nil) { stored.withLock { $0 = budget } }
        func load() -> WhoopRequestBudget? { stored.withLock { $0 } }
        func save(_ budget: WhoopRequestBudget) { stored.withLock { $0 = budget } }
    }

    struct Token: AccessTokenProviding {
        func validAccessToken() async throws -> String { "token" }
    }

    static var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    static func governor(clock: Clock, sleeper: Sleeper = Sleeper(), store: MemoryStore = MemoryStore(), seed: UInt64 = 42)
        -> WhoopTrafficGovernor {
        WhoopTrafficGovernor(
            store: store, installSeed: seed, now: { clock.now }, calendar: utc, sleeper: { sleeper.sleep($0) }
        )
    }
}
