import Foundation
import SceneEngine

/// app 收到的链接（`onOpenURL`）归哪一类（规格 10.6「全组件只放一个 `widgetURL`，目标是 app 屏」、11.3 WHOOP 授权）。纯函数。
///
/// - `longroad://scene`：组件的唯一深链 → 回到场景屏，关掉叠在上面的设置 / 方法页。
/// - `longroad://scene?answer=recovery` (25 December 2026, D-UI-25): the same screen, and over it the page of that part of the picture, as
///   if it had been touched (D-UI-29). The widget's link while an answer of its own stands (`person`, `recovery` or `energy`); any other
///   name is the plain link.
/// - `longroad://whoop/callback`：WHOOP OAuth 回调由 `ASWebAuthenticationSession` 在会话内截获（`WebAuthenticator`），
///   不经 `onOpenURL`。万一经系统落到这里（会话外、例如从浏览器打开），**不处理**：不关设置页（授权结果的提示在那里）、
///   不解析 code / state，也不记 URL（里面带授权码）。
/// - 其余：记日志忽略。
///
/// scheme 与 host 不分大小写（URL 规范）；scene 允许结尾一个斜杠，其余路径一律不认。
public enum AppLink: Sendable, Equatable {
    case scene
    case answer(ScenePart)
    case whoopCallback
    case unknown

    public static func parse(_ url: URL) -> AppLink {
        guard url.scheme?.lowercased() == AppCoreConstants.Links.appScheme else { return .unknown }
        let host = url.host()?.lowercased()
        let path = url.path()
        switch host {
        case "scene" where path.isEmpty || path == "/":
            return answeredPart(of: url).map(AppLink.answer) ?? .scene
        case "whoop" where path == "/callback":
            return .whoopCallback
        default:
            return .unknown
        }
    }

    private static func answeredPart(of url: URL) -> ScenePart? {
        let items: [URLQueryItem] = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let name: String? = items.first { $0.name == AppCoreConstants.Links.answerQuery }?.value
        return name.flatMap { AppCoreConstants.Links.answerParts[$0] }
    }
}
