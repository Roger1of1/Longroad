import Foundation
import VitalsCore
import WhoopClient

/// 把 `WhoopAPI` 的错误收敛成编排器关心的六类。日常结算（`WhoopReading`）与首次启动回填（`WhoopBackfillReading`）共用。
///
/// 「瞬时」与「被拒」的分界是 WHOOP 有没有给出答复：网络层失败（离线、超时、连接中断、取消）、Keychain 读失败说明不了这次请求本身
/// 有什么问题，过一会儿原样重试就会好；WHOOP 5xx 是「服务端出了问题」（`.serverError`，阶段 5 C 线分出：它到了 WHOOP、要计预算、
/// 要退避）；WHOOP 答复了 4xx（401 / 429 之外，含 404）或回包解不开，原样重试多半还是这样。日常结算后三者都等下一个触发；
/// 回填只拿「被拒」当游标坏了的证据（`BackfillService`）。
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

    public func workouts(start: Date, end: Date?) async throws -> [WhoopWorkoutRecord] {
        try await mapping { try await api.workouts(start: start, end: end) }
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

    public func workoutPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<WhoopWorkoutRecord> {
        try await mapping { try await api.workoutPage(start: start, end: end, nextToken: nextToken) }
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
        } catch WhoopError.http(let status) where (500..<600).contains(status) {
            throw WhoopReadError.serverError(status: status)
        } catch WhoopError.http {
            throw WhoopReadError.rejected
        } catch WhoopError.notFound, WhoopError.decoding {
            throw WhoopReadError.rejected
        } catch {
            throw WhoopReadError.transient
        }
    }
}
