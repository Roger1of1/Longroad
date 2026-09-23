import Foundation
import Testing
@testable import WhoopClient

/// 令牌端点的 `application/x-www-form-urlencoded` 正文（第二波 D 组修复）。
///
/// 表单解码把 `+` 当空格、把 `%XX` 还原成字节；正文里任何一个保留字符没编码，服务端读到的就是另一个值。
@Suite("令牌端点表单正文编码")
struct TokenFormBodyTests {

    /// 按表单规则解码（`+` → 空格，再还原百分号编码），模拟令牌端点读到的字段。
    private func decodeForm(_ body: Data) throws -> [String: String] {
        let text = try #require(String(data: body, encoding: .utf8))
        var fields: [String: String] = [:]
        for pair in text.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            try #require(parts.count == 2)
            let name = try #require(parts[0].replacingOccurrences(of: "+", with: " ").removingPercentEncoding)
            let value = try #require(parts[1].replacingOccurrences(of: "+", with: " ").removingPercentEncoding)
            fields[name] = value
        }
        return fields
    }

    @Test("client secret 里的 + 与 = 被编码成 %2B / %3D，服务端按表单解码读回原值而不是空格")
    func plusAndEqualsInSecretSurviveFormDecoding() throws {
        let fields = [
            "grant_type": "refresh_token",
            "refresh_token": "r1+/tok=en==",
            "client_id": "client-1",
            "client_secret": "a+b=c",
        ]
        let body = URLSessionTokenTransport.formBody(fields)
        let text = try #require(String(data: body, encoding: .utf8))

        #expect(text.contains("client_secret=a%2Bb%3Dc"))
        #expect(text.contains("refresh_token=r1%2B%2Ftok%3Den%3D%3D"))
        #expect(try decodeForm(body) == fields)
    }

    @Test("按字段名排序、非保留字符原样、其余字节（& 空格 非 ASCII）一律百分号编码")
    func sortedAndStrictlyEncoded() throws {
        let fields = ["b": "x&y z", "a": "AZaz09-._~", "c": "密钥"]
        let body = URLSessionTokenTransport.formBody(fields)
        let text = try #require(String(data: body, encoding: .utf8))

        #expect(text == "a=AZaz09-._~&b=x%26y%20z&c=%E5%AF%86%E9%92%A5")
        #expect(try decodeForm(body) == fields)
    }
}
