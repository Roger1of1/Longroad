import Foundation
@testable import Ingestion
import Testing
import WhoopClient

/// 令牌提供者直接抛给定的错误：只测适配器把 `WhoopClient` 的错误收敛成编排器的哪一类。
private struct ThrowingTokenProvider: AccessTokenProviding {
    let error: any Error
    func validAccessToken() async throws -> String { throw error }
}

@Suite("WHOOP 读取适配器的错误收敛")
struct WhoopAPIAdapterTests {

    @Test("没有 client ID（没填或已断开）收敛成「未连接」，不是「需要重新授权」")
    func missingCredentialsIsNotConnected() async {
        let adapter = WhoopAPIAdapter(api: WhoopAPI(tokenProvider: ThrowingTokenProvider(error: WhoopError.missingCredentials)))
        await #expect(throws: WhoopReadError.notConnected) {
            _ = try await adapter.recentCycles()
        }
    }

    @Test("令牌被拒仍是「需要重新授权」")
    func needsReauthorizationStays() async {
        let adapter = WhoopAPIAdapter(api: WhoopAPI(tokenProvider: ThrowingTokenProvider(error: WhoopError.needsReauthorization)))
        await #expect(throws: WhoopReadError.needsReauthorization) {
            _ = try await adapter.recentCycles()
        }
    }

    @Test(
        "WHOOP 答复了却拒绝（401 / 404 / 429 之外的 4xx、404、回包解不开）收敛成「被拒」：原样重试多半还是被拒",
        arguments: [WhoopError.http(status: 400), .http(status: 403), .http(status: 422), .notFound, .decoding("坏的 JSON"), .http(status: -1)]
    )
    func answeredButRefusedIsRejected(error: WhoopError) async {
        let adapter = WhoopAPIAdapter(api: WhoopAPI(tokenProvider: ThrowingTokenProvider(error: error)))
        await #expect(throws: WhoopReadError.rejected) {
            _ = try await adapter.cyclePage(start: .distantPast, end: .distantFuture, nextToken: "t")
        }
    }

    @Test(
        "网络层失败（离线、超时、连接中断）、Keychain 读失败、取消仍是「瞬时」：请求没得到答复，与游标无关、不计预算",
        arguments: [
            URLError(.notConnectedToInternet) as any Error, URLError(.timedOut), URLError(.networkConnectionLost),
            WhoopError.keychain(status: -25308), CancellationError(),
        ]
    )
    func unansweredIsTransient(error: any Error) async {
        let adapter = WhoopAPIAdapter(api: WhoopAPI(tokenProvider: ThrowingTokenProvider(error: error)))
        await #expect(throws: WhoopReadError.transient) {
            _ = try await adapter.sleepPage(start: .distantPast, end: .distantFuture, nextToken: nil)
        }
        #expect(!WhoopReadError.transient.reachedWhoop)
    }

    @Test("WHOOP 5xx 收敛成「服务端出错」（阶段 5 C 线从「瞬时」分出）：它打到了 WHOOP、计预算、要退避", arguments: [500, 502, 503, 504, 599])
    func serverErrorsAreDistinct(status: Int) async {
        let adapter = WhoopAPIAdapter(api: WhoopAPI(tokenProvider: ThrowingTokenProvider(error: WhoopError.http(status: status))))
        await #expect(throws: WhoopReadError.serverError(status: status)) {
            _ = try await adapter.recentCycles()
        }
        #expect(WhoopReadError.serverError(status: status).reachedWhoop)
        #expect(WhoopReadError.rateLimited(resetAfter: 1).reachedWhoop && WhoopReadError.rejected.reachedWhoop)
        #expect(!WhoopReadError.notConnected.reachedWhoop && !WhoopReadError.needsReauthorization.reachedWhoop)
    }
}
