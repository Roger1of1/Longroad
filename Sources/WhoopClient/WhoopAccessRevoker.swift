import Foundation
import os

/// 撤销 WHOOP 授权（阶段 5 B 线，裁定 R-P5-B9）：`DELETE https://api.prod.whoop.com/developer/v2/user/access`（WHOOP API v2
/// 「Revoke User OAuth Access」：撤销本人授予这个 OAuth client 的访问令牌，204 无正文；2026-09-24 核对 developer.whoop.com/api）。
///
/// 断开 WHOOP 时在删 Keychain 令牌**之前**尽力调一次：要用令牌才能撤，删了就撤不了。一切失败（未连接、需要重新授权、401、429、5xx、
/// 离线、超时）只报告、不抛——撤销失败不能挡住本机删除；本人仍可在 WHOOP 账户里撤销。不计入每日请求预算（一次性、用户主动）。
public struct WhoopAccessRevoker: Sendable {
    /// 端点路径（接在 `WhoopAPI.baseURL` 之后）。
    public static let path = "/v2/user/access"

    /// 一次撤销的结果。
    public enum Outcome: Sendable, Equatable {
        /// 204：已撤销。
        case revoked
        /// 没有可用的令牌（从没连过、已断开、需要重新授权）：没有发请求。
        case notConnected
        /// WHOOP 答复了别的状态码（401 = 令牌已失效，多半本来就被撤了）。
        case rejected(status: Int)
        /// 没得到答复（离线、超时、连接中断）。
        case unreachable
    }

    private let tokenProvider: any AccessTokenProviding
    private let transport: any APIDeleteTransport
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "whoop-revoke")

    public init(tokenProvider: any AccessTokenProviding, transport: any APIDeleteTransport) {
        self.tokenProvider = tokenProvider
        self.transport = transport
    }

    /// 撤销的完整 URL。
    public static var url: URL? {
        WhoopAPI.baseURL?.appending(path: path)
    }

    public func revoke() async -> Outcome {
        guard let url = Self.url else { return .unreachable }
        let token: String
        do {
            token = try await tokenProvider.validAccessToken()
        } catch {
            logger.notice("没有可用的 WHOOP 令牌，不发撤销请求：\(String(describing: error), privacy: .public)")
            return .notConnected
        }
        do {
            let response = try await transport.delete(url: url, bearer: token)
            if response.statusCode == 204 || response.statusCode == 200 {
                logger.info("WHOOP 授权已撤销")
                return .revoked
            }
            logger.notice("WHOOP 撤销请求被拒：\(response.statusCode, privacy: .public)")
            return .rejected(status: response.statusCode)
        } catch {
            logger.notice("WHOOP 撤销请求没有得到答复：\(String(describing: error), privacy: .public)")
            return .unreachable
        }
    }
}
