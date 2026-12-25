import AppCore
import Foundation
import SceneEngine
import Testing
import WhoopClient

/// app 收到的链接（`onOpenURL`）：组件深链回到场景屏；WHOOP 回调不在这里处理；其余记日志忽略。
@Suite("app 链接")
struct AppLinkTests {

    private func parse(_ string: String) throws -> AppLink {
        AppLink.parse(try #require(URL(string: string)))
    }

    @Test("组件的唯一深链 longroad://scene → 回到场景屏；大小写与结尾斜杠不影响")
    func sceneLink() throws {
        #expect(try parse(AppCoreConstants.Links.scene) == .scene)
        #expect(try parse("longroad://scene") == .scene)
        #expect(try parse("Longroad://scene/") == .scene)
    }

    @Test("The widget's answer opens the app on the same answer; a name nobody knows, or none, is the plain link")
    func answers() throws {
        let parts: [String: ScenePart] = ["person": .you, "recovery": .hill, "energy": .sky]
        #expect(Set(parts.values) == Set(ScenePart.allCases))
        for (name, part) in parts {
            #expect(try parse("longroad://scene?answer=" + name) == .answer(part), "\(name)")
            #expect(try parse("Longroad://scene/?answer=" + name + "&from=widget") == .answer(part), "\(name)")
        }
        #expect(try parse("longroad://scene?answer=weather") == .scene)
        #expect(try parse("longroad://scene?answer=") == .scene)
        #expect(try parse("longroad://scene?answer") == .scene)
        #expect(try parse("longroad://scene?part=recovery") == .scene)
        #expect(try parse("longroad://scene/extra?answer=recovery") == .unknown)
        #expect(try parse("longroad://whoop/callback?answer=recovery") == .whoopCallback)
    }

    @Test("WHOOP 回调（ASWebAuthenticationSession 在会话内截获）认得出来，但不关设置页、不做任何事")
    func whoopCallbackIsNotHandled() throws {
        #expect(try parse(WhoopSession.redirectURI) == .whoopCallback)
        #expect(try parse(WhoopSession.redirectURI + "?code=abc&state=xyz") == .whoopCallback)
    }

    @Test("改名 Longroad（裁定 R-P6-33）：scheme、组件深链与 WHOOP 回调逐字钉住，三处是同一个 scheme")
    func schemeIsLongroad() throws {
        #expect(AppCoreConstants.Links.appScheme == "longroad")
        #expect(AppCoreConstants.Links.scene == "longroad://scene")
        #expect(WhoopSession.redirectURI == "longroad://whoop/callback", "WHOOP Developer Dashboard 登记的回调地址")
        #expect(WhoopSession.callbackScheme == AppCoreConstants.Links.appScheme)
        #expect(try #require(URL(string: WhoopSession.redirectURI)).scheme == WhoopSession.callbackScheme)
    }

    @Test("未知链接：别的 scheme、别的 host、scene 下的多余路径 → 忽略")
    func unknownLinks() throws {
        #expect(try parse("https://example.com/scene") == .unknown)
        #expect(try parse("longroad://settings") == .unknown)
        #expect(try parse("longroad://scene/extra") == .unknown)
        #expect(try parse("longroad://whoop/other") == .unknown)
    }
}
