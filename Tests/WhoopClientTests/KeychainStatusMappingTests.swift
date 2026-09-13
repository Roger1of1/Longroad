import Foundation
import Security
import Testing
@testable import WhoopClient

/// 锁住 `KeychainCredentialStore.decodeReadStatus` 对「不存在」与「读取失败」的区分。
///
/// 不碰真实 Keychain（`swift test` 环境通常没有 Keychain 沙盒权限），
/// 只测这段纯粹的状态映射逻辑：一旦有人把非 `errSecItemNotFound` 的失败
/// 也悄悄映射成 nil，这里就会红。
@Suite("Keychain 状态映射")
struct KeychainStatusMappingTests {

    @Test("成功状态原样返回数据")
    func successReturnsData() throws {
        let data = Data("hello".utf8)
        let result = try KeychainCredentialStore.decodeReadStatus(errSecSuccess, data: data)
        #expect(result == data)
    }

    @Test("未找到映射为 nil，不是错误")
    func notFoundMapsToNil() throws {
        let result = try KeychainCredentialStore.decodeReadStatus(errSecItemNotFound, data: nil)
        #expect(result == nil)
    }

    @Test("其他失败状态（如 errSecInteractionNotAllowed）原样抛出，不与「未找到」混淆")
    func otherFailureThrowsKeychainError() {
        // errSecInteractionNotAllowed == -25308：设备刚重启、还没首次解锁时常见的瞬时失败。
        #expect(throws: WhoopError.keychain(status: errSecInteractionNotAllowed)) {
            _ = try KeychainCredentialStore.decodeReadStatus(errSecInteractionNotAllowed, data: nil)
        }
    }
}
