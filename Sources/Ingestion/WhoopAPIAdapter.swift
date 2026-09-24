import Foundation
import VitalsCore
import WhoopClient

/// 把 `WhoopAPI` 的错误收敛成编排器关心的四类。日常结算（`WhoopReading`）与首次启动回填（`WhoopBackfillReading`）共用。
public struct WhoopAPIAdapter: WhoopReading, WhoopBackfillReading {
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

    public func cyclePage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<CycleRecord> {
        try await mapping { try await api.cyclePage(start: start, end: end, nextToken: nextToken) }
    }

    public func sleepPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<SleepRecord> {
        try await mapping { try await api.sleepPage(start: start, end: end, nextToken: nextToken) }
    }

    public func recoveryPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<RecoveryRecord> {
        try await mapping { try await api.recoveryPage(start: start, end: end, nextToken: nextToken) }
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
