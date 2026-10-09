import Foundation

/// 场景屏叠层第 4 档「需要本人处理」的那一件事（阶段 6 第 3.3 节；规格 11.3「明确入口」）：一个胶囊按钮，点了去设置。
/// 优先级：需要重连 WHOOP > 连接 WHOOP > 去健康 app 填生日与性别（`SceneChrome.resolve`）。
///
/// WHOOP 两项只在生效的夜间来源是 WHOOP 时出现（附录 C 裁定 R-P6-36：只戴 Apple Watch 的人不提示连接 WHOOP）。
public enum SetupPrompt: Sendable, Equatable {
    /// WHOOP 的令牌失效，要重走授权。
    case reconnectWhoop
    /// WHOOP 还没连（没有凭据，或有凭据没授权过）。
    case connectWhoop
    /// 健康 app 里缺生日或性别：引擎不跑。
    case completeProfileInHealth
}
