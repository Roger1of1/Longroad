import AppCore
import Testing

/// 阶段 6 裁定 R-P6-7：连接步骤的画法可替换；WHOOP 回信之前是开发者凭据。
@Suite("WHOOP 连接方式")
struct WhoopConnectMethodTests {

    @Test("常量为 developerCredentials；两种画法的原始值是 DEBUG 启动参数认的名字")
    func constant() {
        #expect(AppCoreConstants.Whoop.connectMethod == .developerCredentials)
        #expect(WhoopConnectMethod.allCases.map(\.rawValue) == ["developerCredentials", "oneTap"])
    }
}
