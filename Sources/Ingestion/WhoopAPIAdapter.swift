import Foundation
import VitalsCore
import WhoopClient

/// 把 `WhoopAPI` 的错误收敛成编排器关心的四类。
public struct WhoopAPIAdapter: WhoopReading {
    private let api: WhoopAPI

    public init(api: WhoopAPI) { self.api = api }

    public func recentCycles() async throws -> [CycleRecord] {
        try await mapping { try await api.recentCycles() }
    }

    public func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord? {
        try await mapping { try await api.recovery(forCycle: cycleID) }
    }

    public func sleeps(start: Date, end: Date?) async throws -> [SleepRecord] {
        try await mapping { try await api.sleeps(start: start, end: end) }
    }

    public func cycles(start: Date, end: Date?) async throws -> [CycleRecord] {
        try await mapping { try await api.cycles(start: start, end: end) }
    }

    private func mapping<T>(_ body: () async throws -> T) async throws -> T {
        do {
            return try await body()
        } catch WhoopError.missingCredentials {
            throw WhoopReadError.notConnected
        } catch WhoopError.needsReauthorization {
            throw WhoopReadError.needsReauthorization
        } catch WhoopError.rateLimited(let resetAfter) {
            throw WhoopReadError.rateLimited(resetAfter: resetAfter)
        } catch {
            throw WhoopReadError.transient
        }
    }
}
