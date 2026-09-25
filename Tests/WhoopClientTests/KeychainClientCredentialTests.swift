import Foundation
import Security
import Testing
@testable import WhoopClient

/// 阶段 6 Task 3：组合根的凭据参数是 `WhoopCredentialStore & WhoopClientCredentialWriting`（UI 测试注入内存实现）；生产的
/// `KeychainCredentialStore` 遵守两者，存取往返不变。用独立的 service 名，碰不到 app 的凭据；`swift test` 进程拿不到钥匙串时
///（没有签名、没有钥匙串访问权限）只核对遵守关系，与 `KeychainStatusMappingTests`「不依赖真实 Keychain」同一口径。
@Suite("Keychain 凭据写入（组合根可注入）")
struct KeychainClientCredentialTests {

    @Test("KeychainCredentialStore 遵守 WhoopClientCredentialWriting、存取往返（secret 为空按公共客户端删掉旧 secret）")
    func conformsAndRoundTrips() throws {
        let store = KeychainCredentialStore(service: "com.thinkspace.dualvitals.tests.\(UUID().uuidString)")
        let writer: any WhoopClientCredentialWriting = store
        let credentials: any WhoopCredentialStore = store
        defer { try? store.removeAll() }
        do {
            try writer.storeClientCredentials(id: "client-1", secret: "secret-1")
        } catch WhoopError.keychain(let status) {
            // 本进程没有钥匙串（CI、未签名的命令行进程）：只核对遵守关系（上面两行即编译期核对）。
            #expect(status != errSecSuccess)
            return
        }
        #expect(try credentials.clientID() == "client-1")
        #expect(try credentials.clientSecret() == "secret-1")
        try writer.storeClientCredentials(id: "client-2", secret: "")
        #expect(try credentials.clientID() == "client-2")
        #expect(try credentials.clientSecret() == nil, "空 secret = 公共客户端，旧 secret 删掉")
        try credentials.removeAll()
        #expect(throws: WhoopError.missingCredentials) { try credentials.clientID() }
    }
}
