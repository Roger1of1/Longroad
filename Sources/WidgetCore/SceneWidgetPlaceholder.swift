import Foundation
import SceneEngine
import VitalsCore

/// 组件画不出今天的场景（或不许显示）时的五种占位（规格 10.6「线稿态」的组件侧兜底：绝不用旧值冒充今日值）。
///
/// 五种画的都是同一张线稿（`parameters`），区别只在字幕位置的那句话（「打开 app」或锁定句）、句前有没有锁、是否还留着专注按钮。无数字。
public enum SceneWidgetPlaceholder: String, Sendable, Equatable, CaseIterable {
    /// schema 标记与本 widget 的 schema 版本不等（承接清单第 10 条），或快照载荷解不开（app 已更新、还没打开过）：
    /// 不打开容器，等主 app 迁移后重写。
    case needsAppUpdate
    /// 从没打开过 app（标记缺失），或库里还没有任何场景快照（首次结算之前）。
    case noScene
    /// 快照过了有效期（`WidgetCoreConstants.horizonHour`）：app 还没为今天写新快照。
    case stale
    /// 容器打不开（不是版本原因），稍后自己重试一次（`WidgetCoreConstants.unavailableRetryInterval`）。
    case unavailable
    /// 权益锁定（阶段 5 B 线 R-P5-B6；阶段 6 Task 11）：nothing bought, the trial or subscription ended, or refunded. 线稿 + 锁定句（「Unlock in Longroad」），
    /// 没有专注按钮、不能点小人，点哪里都经 `widgetURL` 进 app（落锁定叠层）。不打开库（`SceneWidgetLoader`），也就读不到会话状态。
    case locked

    /// 字幕位置的那句话（按 widget 进程的语言，阶段 5 copy-en）。
    public func message(language: CopyLanguage) -> String {
        switch self {
        case .needsAppUpdate: WidgetCopy.openToUpdate.text(language)
        case .noScene, .stale, .unavailable: WidgetCopy.openApp.text(language)
        case .locked: WidgetCopy.locked.text(language)
        }
    }

    /// 那句话前面的 SF Symbol：只有锁定给一把锁（主屏字幕位置、锁屏矩形与圆形；锁屏一行只有字，见 `SceneWidgetInline`）。
    /// 圆形放不下句子，锁是它唯一能说「锁定」的东西。其余占位只有字。
    public var symbol: String? {
        switch self {
        case .locked: "lock.fill"
        case .needsAppUpdate, .noScene, .stale, .unavailable: nil
        }
    }

    /// 占位时是否还给专注按钮。只有快照过期时给：库能读、会话行可信，开一场会话本身就会让 app 写今天的快照；
    /// 其余四种连会话状态都读不到（或 app 从没跑过；锁定时本来就不许开新会话，R-P6-9），按钮只会误导，整块都是深链。
    public var allowsFocusButton: Bool {
        self == .stale
    }

    /// 占位线稿（规格 10.6 线稿态表逐条叠加）：坡面虚线、坡角取 Steady、天空空白、小人线稿停在起点、体型锁持平、站着看路。
    public static let parameters = SceneParameters(
        slopeTier: .gentle,
        position: 0,
        projectedPosition: nil,
        weather: nil,
        body: .level,
        spirit: SceneConstants.Scene.SpiritByTier.steady,
        posture: .standing,
        keyframePhase: 0,
        sketch: [.dashedGround, .emptySky, .figureSketch, .lockedBody],
        figureOpacity: 1,
        subtitle: "",
        ageLine: "",
        sceneVersion: SceneEngine.version,
        // LP4 Step C: line art shows no data, so VoiceOver never calls its spirit "steady" (design §5.4).
        spiritReading: SpiritReading.notAssessed
    )
}
