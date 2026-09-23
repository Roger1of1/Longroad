import AppCore
import Foundation
import Testing
import WhoopClient

/// app 收到的链接（`onOpenURL`）：组件深链回到场景屏；WHOOP 回调不在这里处理；其余记日志忽略。
@Suite("app 链接")
struct AppLinkTests {

    private func parse(_ string: String) throws -> AppLink {
        AppLink.parse(try #require(URL(string: string)))
    }

    @Test("组件的唯一深链 dualvitals://scene → 回到场景屏；大小写与结尾斜杠不影响")
    func sceneLink() throws {
        #expect(try parse(AppCoreConstants.Links.scene) == .scene)
        #expect(try parse("dualvitals://scene") == .scene)
        #expect(try parse("DualVitals://scene/") == .scene)
        #expect(try parse("dualvitals://scene").dismissesOverlays)
    }

    @Test("WHOOP 回调（ASWebAuthenticationSession 在会话内截获）认得出来，但不关设置页、不做任何事")
    func whoopCallbackIsNotHandled() throws {
        #expect(try parse(WhoopSession.redirectURI) == .whoopCallback)
        #expect(try parse(WhoopSession.redirectURI + "?code=abc&state=xyz") == .whoopCallback)
        #expect(try !parse(WhoopSession.redirectURI + "?code=abc&state=xyz").dismissesOverlays,
                "授权进行中设置页不能被关掉：那样会把授权结果的提示一起收掉")
    }

    @Test("未知链接：别的 scheme、别的 host、scene 下的多余路径 → 忽略")
    func unknownLinks() throws {
        #expect(try parse("https://example.com/scene") == .unknown)
        #expect(try parse("dualvitals://settings") == .unknown)
        #expect(try parse("dualvitals://scene/extra") == .unknown)
        #expect(try parse("dualvitals://whoop/other") == .unknown)
        #expect(try !parse("dualvitals://settings").dismissesOverlays)
    }
}
