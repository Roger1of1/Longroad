import Foundation
import Ingestion
import Testing
import WhoopClient

/// 令牌提供者直接抛给定的错误：只测适配器把 `WhoopClient` 的错误收敛成编排器的哪一类。
private struct ThrowingTokenProvider: AccessTokenProviding {
    let error: WhoopError
    func validAccessToken() async throws -> String { throw error }
}

@Suite("WHOOP 读取适配器的错误收敛")
struct WhoopAPIAdapterTests {

    @Test("没有 client ID（没填或已断开）收敛成「未连接」，不是「需要重新授权」")
    func missingCredentialsIsNotConnected() async {
        let adapter = WhoopAPIAdapter(api: WhoopAPI(tokenProvider: ThrowingTokenProvider(error: .missingCredentials)))
        await #expect(throws: WhoopReadError.notConnected) {
            _ = try await adapter.recentCycles()
        }
    }

    @Test("令牌被拒仍是「需要重新授权」")
    func needsReauthorizationStays() async {
        let adapter = WhoopAPIAdapter(api: WhoopAPI(tokenProvider: ThrowingTokenProvider(error: .needsReauthorization)))
        await #expect(throws: WhoopReadError.needsReauthorization) {
            _ = try await adapter.recentCycles()
        }
    }
}
